// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QAbstractListModel>
#include <limits>
#include "../adapters/kde/native/desktop/audiomixer.h"

class AudioTarget : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int volume MEMBER volume)
    Q_PROPERTY(bool muted MEMBER muted)
    Q_PROPERTY(bool default MEMBER isDefault)
public:
    int volume = 100;
    bool muted = false;
    bool isDefault = false;
};
class AudioModel : public QAbstractListModel
{
public:
    explicit AudioModel(QObject *target = nullptr) { if (target) rows.append(target); }
    int rowCount(const QModelIndex &parent = {}) const override { return parent.isValid() ? 0 : rows.size(); }
    QHash<int, QByteArray> roleNames() const override { return {{Qt::UserRole, "PulseObject"}}; }
    QVariant data(const QModelIndex &index, int role) const override {
        return index.isValid() && index.row()<rows.size() && role==Qt::UserRole
            ? QVariant::fromValue(rows.at(index.row())) : QVariant();
    }
    void clear() { beginResetModel();rows.clear();endResetModel(); }
private:
    QList<QObject *> rows;
};
class AudioMenu : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QObject *pulseObject MEMBER target)
    Q_PROPERTY(int itemType MEMBER type)
    Q_PROPERTY(QAbstractItemModel *sourceModel MEMBER source)
    Q_PROPERTY(QObject *cardModel MEMBER cards)
    Q_PROPERTY(QObject *visualParent MEMBER anchor)
    Q_PROPERTY(bool hasContent MEMBER hasContent)
    Q_PROPERTY(bool visible MEMBER visible)
public:
    enum ItemType { None, Sink, SinkInput, Source, SourceOutput };
    Q_ENUM(ItemType)
    QObject *target = nullptr, *cards = nullptr, *anchor = nullptr;
    QAbstractItemModel *source = nullptr;
    int type = None, opens = 0;
    bool hasContent = true, visible = false;
    Q_INVOKABLE void openRelative() { ++opens;visible=true; }
};
class ReadOnlyAudioMenu : public AudioMenu
{
    Q_OBJECT
    Q_PROPERTY(QObject *pulseObject READ pulseObject)
public:
    QObject *pulseObject() const { return target; }
};
class FakeMicrophoneTest : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QObject *source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(double volumeLevel READ volumeLevel NOTIFY volumeLevelChanged)
    Q_PROPERTY(bool hasRecording READ hasRecording NOTIFY hasRecordingChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(bool recording READ recording NOTIFY recordingChanged)
public:
    QObject *m_source = nullptr;
    double m_volumeLevel = 0.0;
    bool m_hasRecording = false;
    bool m_playing = false;
    bool m_recording = false;
    int starts = 0, stops = 0, plays = 0, stopPlays = 0, clears = 0, cleanups = 0;
    QObject *source() const { return m_source; }
    void setSource(QObject *source) {
        if (m_source == source) return;
        m_source = source;
        emit sourceChanged();
    }
    double volumeLevel() const { return m_volumeLevel; }
    bool hasRecording() const { return m_hasRecording; }
    bool playing() const { return m_playing; }
    bool recording() const { return m_recording; }
    Q_INVOKABLE void startRecording() { ++starts; m_playing = false; m_recording = true; m_hasRecording = false; emit recordingChanged(); }
    Q_INVOKABLE void stopRecording() { ++stops; if (m_recording) { m_recording = false; m_hasRecording = true; emit recordingChanged(); emit hasRecordingChanged(); emit recordingFinished(); } }
    Q_INVOKABLE void playRecording() { ++plays; m_playing = true; emit playingChanged(); }
    Q_INVOKABLE void stopPlaying() { ++stopPlays; if (m_playing) { m_playing = false; emit playingChanged(); emit playbackFinished(); } }
    Q_INVOKABLE void clearRecording() { ++clears; m_hasRecording = false; emit hasRecordingChanged(); }
    Q_INVOKABLE void cleanupStreams() { ++cleanups; m_recording = false; m_playing = false; }
signals:
    void volumeLevelChanged();
    void sourceChanged();
    void hasRecordingChanged();
    void showErrorMessage(const QString &message);
    void recordingFinished();
    void playbackFinished();
    void playingChanged();
    void recordingChanged();
};
class AudioMixerTest : public QObject
{
    Q_OBJECT
    void configure(AudioMixer &mixer, AudioModel &outputs, AudioModel &inputs,
        AudioModel &playback, AudioModel &recording) {
        mixer.m_active=true;mixer.m_available=true;
        mixer.m_normalVolume=65536;mixer.m_maximumVolume=98304;
        mixer.m_outputs=&outputs;mixer.m_inputs=&inputs;
        mixer.m_playback=&playback;mixer.m_recording=&recording;
    }
private slots:
    void writesOnlyCurrentNativeTargets() {
        AudioTarget output, input, stream, foreign;
        AudioModel outputs(&output), inputs(&input), playback(&stream), recording;
        AudioMixer mixer;configure(mixer,outputs,inputs,playback,recording);
        QVERIFY(mixer.setVolume(&output,65536));QCOMPARE(output.volume,65536);
        QVERIFY(!mixer.setVolume(&foreign,65536));QCOMPARE(foreign.volume,100);
        QVERIFY(!mixer.setVolume(&output,std::numeric_limits<double>::quiet_NaN()));
        QVERIFY(!mixer.setVolume(&output,98305));QCOMPARE(output.volume,65536);
        QVERIFY(mixer.setMuted(&input,true));QVERIFY(input.muted);QVERIFY(!output.muted);
        QVERIFY(mixer.setDefault(&output));QVERIFY(output.isDefault);
        QVERIFY(!mixer.setDefault(&stream));QVERIFY(!stream.isDefault);
        outputs.clear();QVERIFY(!mixer.setMuted(&output,true));QVERIFY(!output.muted);
    }
    void optionsRequireTheMatchingNativeModel() {
        AudioTarget output, stream;
        AudioModel outputs(&output), inputs, playback(&stream), recording;
        AudioMixer mixer;configure(mixer,outputs,inputs,playback,recording);
        AudioMenu menu;QObject cards, anchor;
        mixer.m_menu=&menu;mixer.m_cards=&cards;
        QVERIFY(!mixer.openOptions(&stream,0,&anchor));QCOMPARE(menu.opens,0);
        QVERIFY(mixer.openOptions(&stream,2,&anchor));QCOMPARE(menu.opens,1);
        QCOMPARE(menu.target,&stream);QCOMPARE(menu.type,int(AudioMenu::SinkInput));
        QCOMPARE(menu.source,&outputs);
    }
    void anOpenNativeMenuCannotBeRetargeted() {
        AudioTarget output, input;
        AudioModel outputs(&output), inputs(&input), playback, recording;
        AudioMixer mixer;configure(mixer,outputs,inputs,playback,recording);
        AudioMenu menu;QObject cards, anchor;
        mixer.m_menu=&menu;mixer.m_cards=&cards;
        QVERIFY(mixer.openOptions(&output,0,&anchor));
        QVERIFY(!mixer.openOptions(&input,1,&anchor));
        QCOMPARE(menu.target,&output);QCOMPARE(menu.opens,1);
    }
    void failedNativePropertyNeverOpensStaleOptions() {
        AudioTarget output;
        AudioModel outputs(&output), inputs, playback, recording;
        AudioMixer mixer;configure(mixer,outputs,inputs,playback,recording);
        ReadOnlyAudioMenu menu;QObject cards, anchor;
        mixer.m_menu=&menu;mixer.m_cards=&cards;
        QVERIFY(!mixer.openOptions(&output,0,&anchor));QCOMPARE(menu.opens,0);
    }
    void micTestTargetsOnlyInputsAndCleansUpStreams() {
        AudioTarget output, input, otherInput, foreign;
        AudioModel outputs(&output), inputs(&input), playback, recording;
        AudioMixer mixer;
        configure(mixer, outputs, inputs, playback, recording);
        FakeMicrophoneTest mic;
        mixer.attachInputsModel(&inputs);
        mixer.attachMicTest(&mic);
        QVERIFY(mixer.micTestAvailable());
        // Output or foreign objects are rejected as microphone test sources.
        QVERIFY(!mixer.startMicTest(&output));
        QVERIFY(!mixer.startMicTest(&foreign));
        QCOMPARE(mic.starts, 0);
        // Starting on a valid input target forwards source + starts capture.
        QVERIFY(mixer.startMicTest(&input));
        QCOMPARE(mic.source(), &input);
        QCOMPARE(mixer.micTestTarget(), &input);
        QCOMPARE(mic.starts, 1);
        QVERIFY(mixer.micTestRecording());
        mic.m_volumeLevel = 0.65;
        emit mic.volumeLevelChanged();
        QCOMPARE(mixer.micTestLevel(), 0.65);
        // Stopping records sample and allows playback.
        QVERIFY(mixer.stopMicTest());
        QVERIFY(!mixer.micTestRecording());
        QVERIFY(mixer.micTestHasRecording());
        QVERIFY(mixer.playMicTest());
        QCOMPARE(mic.plays, 1);
        QVERIFY(mixer.micTestPlaying());
        QVERIFY(mixer.stopMicTestPlayback());
        QVERIFY(!mixer.micTestPlaying());
        // Error signal surfaces cleanly until cleared.
        emit mic.showErrorMessage(QStringLiteral("Failed to create stream"));
        QCOMPARE(mixer.micTestError(), QStringLiteral("Failed to create stream"));
        // Removing active input model target clears owned capture streams.
        QVERIFY(mixer.startMicTest(&input));
        inputs.clear();
        QCOMPARE(mixer.micTestTarget(), nullptr);
        QCOMPARE(mic.source(), nullptr);
        QVERIFY(!mixer.micTestRecording());
        QVERIFY(!mixer.micTestHasRecording());
        QCOMPARE(mixer.micTestError(), QString());
        QVERIFY(mic.cleanups >= 1);
        // Disabling mixer also tears down owned streams cleanly.
        AudioModel inputs2(&otherInput);
        configure(mixer, outputs, inputs2, playback, recording);
        mixer.attachInputsModel(&inputs2);
        mixer.attachMicTest(&mic);
        QVERIFY(mixer.startMicTest(&otherInput));
        const int beforeClearCleanups = mic.cleanups;
        mixer.clear();
        QVERIFY(mic.cleanups > beforeClearCleanups);
        QVERIFY(!mixer.micTestAvailable());
    }
};
QTEST_GUILESS_MAIN(AudioMixerTest)
#include "audio_mixer_test.moc"
