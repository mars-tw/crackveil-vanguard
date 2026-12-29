# 裂隙先鋒｜Crackveil Vanguard

[Android 隱私權政策](https://mars-tw.github.io/crackveil-vanguard/android-privacy.html) · [Google Play Games integration](tools/play-games/)


從月牙村出發，沿著廢城的岔路打怪、尋寶，集齊鑰匙挑戰首領。

![先鋒、死靈法師與雷鳴術士](docs/cover.png)

## 下載

[App Store](https://apps.apple.com/tw/app/crackveil-vanguard/id6819988599)　[Android 安裝檔（APK）](https://github.com/mars-tw/crackveil-vanguard/releases/download/v2.0.0/crackveil-vanguard-2.0.0.apk)

iPhone 與 iPad 需要 iOS 或 iPadOS 15 以上。Android 需要 7.0 以上的 64 位元 ARM 裝置。

這份 APK 使用測試簽章與測試廣告，進度存在裝置上，沒有連到正式雲端備份服務。開源版保留遊戲音效，未收錄商店版的五首配樂。若手機已裝了不同簽章的版本，請保留原版和進度，改用另一台裝置試玩。

以前在這台裝置玩過網頁版？用原本的瀏覽器開啟[介紹頁](https://mars-tw.github.io/crackveil-vanguard/)，複製舊進度碼。打開裂隙先鋒 2.0.0，點「設定」→「匯入網頁版備份」→「貼上備份碼」。核對等級、通關數和金幣，確認無誤再點「確定匯入」。匯入會取代目前的進度。要復原，回到同一頁點「換回匯入前的進度」。App 只保留最近一次匯入前的存檔。

## 手機畫面

<a href="docs/market.png"><img src="docs/market.png" width="410" alt="先鋒在薔薇舊市揮劍迎戰石獸"></a>
<a href="docs/steps.png"><img src="docs/steps.png" width="410" alt="雷鳴術士在送葬石階迎戰盾兵"></a>
<a href="docs/village.png"><img src="docs/village.png" width="410" alt="月牙村中央噴泉前的任務官和先鋒"></a>
<a href="docs/skills.png"><img src="docs/skills.png" width="410" alt="先鋒的技能樹與燈刃的四種變化"></a>
<a href="docs/armor.png"><img src="docs/armor.png" width="410" alt="金甲先鋒在樣式幻化中預覽日冕聖誓戰刃"></a>

## 怎麼玩

- 先鋒提劍衝進怪群，死靈法師召來骨兵牽制敵人，雷鳴術士能用一道閃電打中好幾隻怪。
- 打怪集滿能量，引出守鑰者。集齊這一關的鑰匙，就能打開通往首領的門。
- 背包滿了就開回城門，回月牙村鑑定裝備、賣掉用不到的東西。補好藥水，再從月門回到原地。
- 在暫停選單打開技能樹，挑好招式，再拖到下方的欄位。想試新打法，配點可以免費重設。
- 十張地圖裡藏了 12 道謎題。找不到下一條線索時，回村問問神秘旅人。

## 自己編譯

請先安裝 Git 和 Python 3.11 以上版本，接著在專案根目錄用 Bash 執行指令。安裝程式會把 Godot 4.7.2、匯出範本和 bundletool 放在專案外。兩個平台各用一個工具目錄。

### iPhone 與 iPad

在 Mac 安裝 Xcode 與 iOS SDK。下列指令會產生 Xcode 專案，並連結 Google Mobile Ads 和使用者同意管理套件。

```sh
TOOLS="$HOME/crackveil-ios-tools"
python3 tools/install_native_toolchain.py --output "$TOOLS"
GODOT=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["godot"])' "$TOOLS/toolchain.json")
python3 tools/export_mobile.py --target ios --source-only --godot "$GODOT"
open export/native/ios/CrackveilVanguard.xcodeproj
```

在 Xcode 選擇 CrackveilVanguard，打開 Signing & Capabilities，設定自己的 Team 和可用的 Bundle Identifier。等套件解析完成，選擇已連接的裝置，再按 Run。再次匯出前，請先把原本的 `export/native/ios` 移到專案外。

### Android

安裝 JDK 21、Android SDK Platform 36 與 Build Tools 36.1.0，設定 `JAVA_HOME` 和 `ANDROID_HOME`。第一次建置需要連網下載 Gradle 相依套件。

```sh
TOOLS="$HOME/crackveil-android-tools"
python3 tools/install_native_toolchain.py --output "$TOOLS" --android-sdk "$ANDROID_HOME"
GODOT=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["godot"])' "$TOOLS/toolchain.json")
python3 tools/export_mobile.py --target android --godot "$GODOT" --jdk "$JAVA_HOME" --android-sdk "$ANDROID_HOME" --bundletool "$TOOLS/bundletool-1.18.3.jar"
```

在最後一行加上 `--apk-only` 就只會產生 APK。未簽章的檔案都放在 `export/native`。要在手機上安裝，請先用 Android SDK 的 `zipalign` 對齊 APK，再用 `apksigner` 和自己的金鑰簽章。請把金鑰留在專案外。

兩個平台都使用 Google 的測試廣告。雲端備份預設關閉。若要連接自己的相容服務，請把 `scripts/net/cloud.gd` 的 `host` 和 `r8/coop.gd` 的允許位址設成同一個服務網址。

## 授權與支援

[MIT 授權](LICENSE) · [素材與套件來源](CREDITS.md) · [更新紀錄](CHANGELOG.md) · [隱私說明](https://mars-tw.github.io/crackveil-vanguard/privacy.html) · [玩家支援](https://mars-tw.github.io/crackveil-vanguard/support.html)
