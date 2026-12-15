#include "station.h"
#include <QFileInfo>
#include <QDir>
#include <QSet>
#include <QStandardPaths>
#include <KLocalizedString>
#include <algorithm>
#include <QUrl>

Q_GLOBAL_STATIC(Station, stationInstance)

Station::Station(QObject *parent)
{
    refreshShaders();
}

Station * Station::instance()
{
    return stationInstance();
}


bool Station::isValidUrl(const QString &url)
{
    QUrl m_url(url);
    if(m_url.isLocalFile())
    {
        QFileInfo file(QUrl(url).toLocalFile());
        return file.exists();
    }else
    {
        return m_url.isValid();
    }
}


QString Station::resolveUrl(const QString &url, const QString &dir)
{
    if(url.contains(" "))
        return QString();

    QUrl m_dir = QUrl::fromLocalFile(dir+"/");
    QUrl m_url (url);

           // if(!m_url.isRelative())
           //     return url;
    auto const resolved = m_dir.resolved(m_url).toString();
    qDebug() << "RESOLVED URL" << resolved << m_dir << m_url;
    return resolved;
}

QString Station::splitWorkingDirectory(const QString &directory)
{
    return QFileInfo(directory).isDir() ? directory : QDir::homePath();
}

void Station::refreshShaders()
{
    QVariantList shaders;
    shaders.append(QVariantMap{{QStringLiteral("name"), i18n("None")},
                               {QStringLiteral("fileName"), QString()},
                               {QStringLiteral("url"), QUrl()}});
    QSet<QString> names;
    const auto locations = QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation);
    for (const QString &location : locations)
    {
        const QDir directory(location + QStringLiteral("/shaders/mauikit-terminal"));
        const auto files = directory.entryInfoList({QStringLiteral("*.glsl")}, QDir::Files | QDir::Readable,
                                                   QDir::Name | QDir::IgnoreCase);
        for (const QFileInfo &file : files)
        {
            // XDG lists the user's data directory first. Its files override
            // system shaders with the same filename.
            if (names.contains(file.fileName()))
                continue;
            names.insert(file.fileName());
            shaders.append(QVariantMap{{QStringLiteral("name"), file.fileName()},
                                       {QStringLiteral("fileName"), file.fileName()},
                                       {QStringLiteral("url"), QUrl::fromLocalFile(file.absoluteFilePath())}});
        }
    }
    std::stable_sort(shaders.begin() + 1, shaders.end(), [](const QVariant &left, const QVariant &right) {
        return QString::compare(left.toMap().value(QStringLiteral("name")).toString(),
                                right.toMap().value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
    });
    if (m_shaders != shaders)
    {
        m_shaders = shaders;
        Q_EMIT shadersChanged();
    }
}
