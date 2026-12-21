<?xml version="1.0" encoding="UTF-8"?>

<xsl:stylesheet version="1.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:exsl="http://exslt.org/common"
  xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks"
  exclude-result-prefixes="exsl">

  <xsl:output method="xml" encoding="UTF-8" indent="yes"/>

  <!-- Managed places and their display order -->
  <xsl:variable name="layout">
    <place key="home"      title="Home"      icon="user-home"        url="@home@"/>
    <place key="desktop"   title="Desktop"   icon="user-desktop"     url="@desktop@"/>
    <place key="documents" title="Documents" icon="folder-documents" url="@documents@"/>
    <place key="projects"  title="Projects"  icon="folder"           url="@projects@"/>
    <place key="downloads" title="Downloads" icon="folder-downloads" url="@downloads@"/>
    <place key="music"     title="Music"     icon="folder-music"     url="@music@"/>
    <place key="pictures"  title="Pictures"  icon="folder-pictures"  url="@pictures@"/>
    <place key="videos"    title="Videos"    icon="folder-videos"    url="@videos@"/>
    @ramdisks@
    <place key="trash"     title="Trash"     icon="user-trash"       url="@trash@"/>
  </xsl:variable>

  <xsl:variable name="places" select="exsl:node-set($layout)/place"/>

  <!-- Find existing managed bookmarks and KDE defaults -->
  <xsl:variable name="managed" select="/xbel/bookmark[
    info/metadata/hkkPlace = $places/@key or
    info/metadata/hkkPlace = 'ramdisk' or
    (info/metadata/isSystemItem = 'true' and title = $places/@title) or
    (title = 'Projects' and (@href = '@legacy@' or @href = '@legacy@/'))
  ]"/>

  <xsl:template match="/">
    <xsl:if test="not(xbel)">
      <xsl:message terminate="yes">Expected XBEL</xsl:message>
    </xsl:if>

    <xbel>
      <xsl:copy-of select="xbel/@* | xbel/info"/>

      <!-- Generate enabled bookmarks -->
      <xsl:for-each select="$places[@url != '']">
        <xsl:variable name="name" select="@title"/>
        <xsl:variable name="id" select="$managed[title = $name]/info/metadata/ID"/>

        <bookmark href="{@url}">
          <title>
            <xsl:value-of select="@title"/>
          </title>

          <info>
            <metadata owner="http://freedesktop.org">
              <bookmark:icon name="{@icon}"/>
            </metadata>

            <metadata owner="http://www.kde.org">
              <hkkPlace>
                <xsl:value-of select="@key"/>
              </hkkPlace>

              <ID>
                <xsl:choose>
                  <xsl:when test="$id">
                    <xsl:value-of select="$id"/>
                  </xsl:when>
                  <xsl:otherwise>hkk-<xsl:value-of select="@key"/></xsl:otherwise>
                </xsl:choose>
              </ID>

              <xsl:if test="@key != 'projects' and not(starts-with(@key, 'ramdisk:'))">
                <isSystemItem>true</isSystemItem>
              </xsl:if>
            </metadata>
          </info>
        </bookmark>
      </xsl:for-each>

      <!-- Preserve unmanaged bookmarks and device entries -->
      <xsl:copy-of select="xbel/*[
        not(self::info) and count(. | $managed) != count($managed)
      ]"/>
    </xbel>
  </xsl:template>
</xsl:stylesheet>
