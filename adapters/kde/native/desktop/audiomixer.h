// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QAbstractItemModel>
#include <QPointer>
#include <QQmlParserStatus>
#include <QtQml/qqmlregistration.h>
#include <QList>

// Optional plasma-pa runtime types remain behind this capability boundary.
// The models returned here are KDE's models, never a mirrored device catalogue.
class AudioMixer : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    QML_ELEMENT
    Q_INTERFACES(QQmlParserStatus)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY stateChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)
    Q_PROPERTY(QAbstractItemModel *outputs READ outputs NOTIFY stateChanged)
    Q_PROPERTY(QAbstractItemModel *inputs READ inputs NOTIFY stateChanged)
    Q_PROPERTY(QAbstractItemModel *playback READ playback NOTIFY stateChanged)
    Q_PROPERTY(QAbstractItemModel *recording READ recording NOTIFY stateChanged)
    Q_PROPERTY(double normalVolume READ normalVolume NOTIFY stateChanged)
    Q_PROPERTY(double maximumVolume READ maximumVolume NOTIFY stateChanged)
    Q_PROPERTY(bool micTestAvailable READ micTestAvailable NOTIFY micTestChanged)
    Q_PROPERTY(QObject *micTestTarget READ micTestTarget NOTIFY micTestChanged)
    Q_PROPERTY(bool micTestRecording READ micTestRecording NOTIFY micTestChanged)
    Q_PROPERTY(bool micTestPlaying READ micTestPlaying NOTIFY micTestChanged)
    Q_PROPERTY(bool micTestHasRecording READ micTestHasRecording NOTIFY micTestChanged)
    Q_PROPERTY(double micTestLevel READ micTestLevel NOTIFY micTestChanged)
    Q_PROPERTY(QString micTestError READ micTestError NOTIFY micTestChanged)
public:
    explicit AudioMixer(QObject *parent = nullptr) : QObject(parent) {}
    ~AudioMixer() override { clear(); }
    void classBegin() override {}
    void componentComplete() override;
    bool active() const { return m_active; }
    bool available() const { return m_available; }
    QString lastError() const { return m_lastError; }
    void setActive(bool active);
    QAbstractItemModel *outputs() const { return m_outputs; }
    QAbstractItemModel *inputs() const { return m_inputs; }
    QAbstractItemModel *playback() const { return m_playback; }
    QAbstractItemModel *recording() const { return m_recording; }
    double normalVolume() const { return m_normalVolume; }
    double maximumVolume() const { return m_maximumVolume; }
    bool micTestAvailable() const { return m_available && m_micTest != nullptr; }
    QObject *micTestTarget() const { return m_micTestTarget; }
    bool micTestRecording() const;
    bool micTestPlaying() const;
    bool micTestHasRecording() const;
    double micTestLevel() const;
    QString micTestError() const { return m_micTestError; }
    Q_INVOKABLE bool setVolume(QObject *target, double volume);
    Q_INVOKABLE bool setMuted(QObject *target, bool muted);
    Q_INVOKABLE bool setDefault(QObject *target);
    Q_INVOKABLE bool openOptions(QObject *target, int kind, QObject *anchor);
    Q_INVOKABLE bool startMicTest(QObject *target);
    Q_INVOKABLE bool stopMicTest();
    Q_INVOKABLE bool playMicTest();
    Q_INVOKABLE bool stopMicTestPlayback();
    Q_INVOKABLE bool clearMicTest();
signals:
    void stateChanged();
    void micTestChanged();
private slots:
    void onMicTestError(const QString &message);
private:
    friend class AudioMixerTest;
    void load();
    void clear();
    QObject *create(const QString &type);
    void attachMicTest(QObject *micTest);
    void attachInputsModel(QAbstractItemModel *inputs);
    bool invokeMicMethod(const char *signature) const;
    bool setMicSource(QObject *target) const;
    void teardownMicTest();
    bool contains(QObject *target, bool devicesOnly = false) const;
    bool m_complete = false;
    bool m_active = false;
    bool m_available = false;
    QString m_lastError;
    QString m_micTestError;
    QList<QObject *> m_owned;
    QList<QMetaObject::Connection> m_micTestConnections;
    QList<QMetaObject::Connection> m_inputsConnections;
    QPointer<QAbstractItemModel> m_outputs, m_inputs, m_playback, m_recording;
    QPointer<QObject> m_menu, m_cards, m_micTest, m_micTestTarget;
    double m_normalVolume = 0;
    double m_maximumVolume = 0;
};
