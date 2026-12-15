#pragma once

#include <QObject>
#include <QVariantList>

class Station : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList shaders READ shaders NOTIFY shadersChanged)

public:
    explicit Station(QObject *parent = nullptr);
    static Station *instance();
    QVariantList shaders() const { return m_shaders; }

public Q_SLOTS:
    void refreshShaders();
    static bool isValidUrl(const QString &url);
    static QString resolveUrl(const QString &url, const QString &dir);
    static QString splitWorkingDirectory(const QString &directory);

Q_SIGNALS:
    void shadersChanged();

private:
    QVariantList m_shaders;
};

