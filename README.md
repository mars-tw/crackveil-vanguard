# 裂隙先鋒｜Crackveil Vanguard

帶隊封住三座封印石，趁怪潮還沒把你圍住，先把首領引出來。

![裂隙先鋒的先鋒隊長、死靈法師與雷鳴術士](docs/cover.png)

## 下載

[App Store](https://apps.apple.com/tw/app/crackveil-vanguard/id6819988599)　[Android 安裝檔（APK）](https://github.com/mars-tw/crackveil-vanguard/releases/download/v1.2.10/crackveil-vanguard-1.2.10.apk)

iPhone 與 iPad 需要 iOS 或 iPadOS 15 以上。Android 需要 7.0 以上的 64 位元 ARM 裝置。

APK 使用測試簽章，廣告也採用測試單元。單機進度存放在裝置上，這份 APK 沒有連到正式備份服務。若手機上已有不同簽章的版本，請先保留原版與進度，改用另一台裝置試玩。

## 手機畫面

<a href="docs/captains.png"><img src="docs/captains.png" width="410" alt="三位隊長與出擊準備"></a>
<a href="docs/seal.png"><img src="docs/seal.png" width="410" alt="小隊站上封印石"></a>
<a href="docs/elite.png"><img src="docs/elite.png" width="410" alt="翠蘚花園的菁英戰"></a>
<a href="docs/reef.png"><img src="docs/reef.png" width="410" alt="珊湖遺都的怪潮"></a>
<a href="docs/map.png"><img src="docs/map.png" width="410" alt="遠征新境的關卡地圖"></a>

## 怎麼玩

- 選先鋒隊長近身連斬，換死靈法師召喚守靈，或讓雷鳴術士的閃電在敵群間跳躍。
- 橫握手機，左手帶隊移動，右手點按或長按技能。腳下冒出紅光就先撤，等火熄了再回來封印。
- 走到封印石旁，隊員會自己跟上。封到一半先躲開，回來還能接著封。
- 戰場上撿到的裝備只用到這一局。看到金字或紅字的珍品，回大廳就能試穿，下一場接著用。

## 自己編譯

在乾淨的 Git 副本根目錄執行以下指令。需要 Git、Python 3.11 以上與 Godot 4.7.2。安裝工具會下載編輯器、匯出範本和 bundletool，請把工具放在專案外。以下以 Bash 為例。

### iPhone 與 iPad

在 Mac 安裝 Xcode 與 iOS SDK。執行下列指令，產生含 Google Mobile Ads 與同意管理套件的 Xcode 專案。

```sh
TOOLS="$HOME/crackveil-tools"
python3 tools/install_native_toolchain.py --output "$TOOLS"
GODOT=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["godot"])' "$TOOLS/toolchain.json")
python3 tools/export_mobile.py --target ios --source-only --godot "$GODOT"
open export/native/ios/CrackveilVanguard.xcodeproj
```

在 Xcode 選擇 CrackveilVanguard，於 Signing & Capabilities 設定自己的 Team 和可用的 Bundle Identifier。等套件解析完成，選擇已連接的裝置，按 Run。再次匯出前，先把原本的 export/native/ios 移到專案外。

### Android

安裝 JDK 21、Android SDK Platform 36 與 Build Tools 36.1.0，設定 JAVA_HOME 和 ANDROID_HOME。第一次建置需連網下載 Gradle 相依套件。

```sh
TOOLS="$HOME/crackveil-tools"
python3 tools/install_native_toolchain.py --output "$TOOLS" --android-sdk "$ANDROID_HOME"
GODOT=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["godot"])' "$TOOLS/toolchain.json")
python3 tools/export_mobile.py --target android --godot "$GODOT" --jdk "$JAVA_HOME" --android-sdk "$ANDROID_HOME" --bundletool "$TOOLS/bundletool-1.18.3.jar"
```

未簽章的 APK 與 AAB 放在 export/native。自行安裝時，請用 Android SDK 的 zipalign 與 apksigner 處理 APK，使用自己的金鑰，並將金鑰留在專案外。

兩個平台的雲端備份服務預設指向範例位址。如有相容的服務，請一併設定 scripts/services/backup_account.gd 和 scripts/services/cloud_sync.gd 的 HOST。

## 授權與支援

[MIT 授權](LICENSE) · [素材與套件來源](CREDITS.md) · [更新紀錄](CHANGELOG.md) · [隱私說明](https://mars-tw.github.io/crackveil-vanguard/privacy.html) · [玩家支援](https://mars-tw.github.io/crackveil-vanguard/support.html)
