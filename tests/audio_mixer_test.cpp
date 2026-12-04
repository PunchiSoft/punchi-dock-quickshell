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
};
QTEST_GUILESS_MAIN(AudioMixerTest)
#include "audio_mixer_test.moc"
