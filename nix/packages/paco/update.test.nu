use std/assert
use update.nu latest-release

let feed = '<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <item><enclosure url="https://paco-assets.kiok.jp/releases/Paco-1.0.1-9.dmg"/></item>
    <item><enclosure url="https://paco-assets.kiok.jp/releases/Paco-1.0.1-11.dmg"/></item>
    <item><enclosure url="https://paco-assets.kiok.jp/releases/Paco-1.0.1-10.dmg"/></item>
    <item>
      <sparkle:channel>beta</sparkle:channel>
      <enclosure url="https://paco-assets.kiok.jp/releases/Paco-1.1.0-12.dmg"/>
    </item>
    <item><enclosure url="https://example.invalid/releases/Paco-2.0.0-20.dmg"/></item>
  </channel>
</rss>'

assert equal ($feed | from xml | latest-release) {version: "1.0.1", rev: "11"}
assert error {|| '<rss><channel/></rss>' | from xml | latest-release }
