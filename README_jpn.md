<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="ARMOR-IOS-CONTROL banner" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  <a href="README.md">🇺🇸 English</a> |
  <a href="README_spa.md">🇪🇸 Español</a> |
  <a href="README_fra.md">🇫🇷 Français</a> |
  <a href="README_ita.md">🇮🇹 Italiano</a> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  <a href="README_zho.md">🇨🇳 简体中文</a> |
  🇯🇵 <b>日本語</b> |
  <a href="README_por.md">🇵🇹 Português</a>
</p>

### ARMOR-SERVER の iPhone オペレータークライアント：状態、警戒、警報、警報盤、カメラ、アシスタント。8 言語対応

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Language">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Tests-588%20passing-2ea44f.svg" alt="Tests">
  <img src="https://img.shields.io/badge/Version-0.1.2-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**正直さのチェック - 今日動いているもの:** アプリのルール（サーバー接続、応答の解析、アドレスの選択、端末ロック、セッションの保管庫、証明書の信頼、警報ポリシー、ユースケース、MJPEG の切り出し）は Swift パッケージ `ArmorCore` にあり、macOS または Linux で `swift test` により実行される 588 件の単体テストでカバーされています。`tools/ios_lint.py` は Mac なしで構造、8 言語の表、契約を検査します。**まだ**証明されていないもの：SwiftUI の画面と iPhone が必要な部分（Face ID、キーチェーン、証明書ルール、ライブカメラ、Firebase 経由のプッシュ）は、Xcode でのビルドも実機での実行もしていません。また、アプリは模擬サーバーと模擬ウォッチを相手に、切断や障害も含めて端から端まで動きます（証拠：シミュレーター）。

---

## 📋 ひと目で

| | |
|---|---|
| バージョン | `0.1.2` |
| 成熟度 | 足場段階 |
| 役割 | ARMOR-SERVER 用の iPhone オペレーター向けクライアント（ファミリー：Clients、親：ARMOR-SERVER） |
| 技術 | Swift 5.9+ / SwiftUI, iOS 16+ |
| テスト | 588 (`swift test`) |
| 言語 | 8（言語ごとに 1425 フレーズ、`ios_lint.py` が検査） |
| 動作環境 | iOS 16+ の iPhone。テストは macOS または Linux で実行 |
| 実機での確認 | iPhone や Apple Watch ではまだ実行していません。ルールは Linux でテスト済みで、アプリは模擬サーバーと模擬ウォッチを相手に動きます |
| シミュレーション | 模擬サーバー（`SimulatedServer`）と模擬ウォッチ（`SimulatedWatch`）により、ハードウェアなしでアプリを端から端まで動かせます。シナリオテストが実際のコントローラーを駆動します |
| ライセンス | GPL-3.0-or-later |

**移動先：** [概要](#-概要) · [アーキテクチャ](#-アーキテクチャ) · [セキュリティ](#-セキュリティと安全) · [インターフェース](#-インターフェース) · [設定](#-設定) · [クイックスタート](#-クイックスタート) · [テスト](#-テスト) · [トラブルシューティング](#-トラブルシューティング) · [構成](#-リポジトリの構成) · [関連](#-関連プロジェクト)

## 🚦 プロジェクトの状況

各行はこのリポジトリの一部分で、信号は今日どこまで進んでいるかを示します。計画ではなく、リポジトリが示せるもの（テスト、ビルド、実行）に基づいて書かれています。

🟢 完了・検証済み · 🟡 動作する（既知の制限あり） · 🟠 一部のみ、または未検証 · 🔴 未実装または動作しない

| 領域 | 状態 | ここでの意味 |
|---|---|---|
| ソフトウェア | 🟡 | アプリの規則は Swift パッケージ（`ArmorCore`）で、SwiftUI アプリは macOS の CI でシミュレーター向けにビルドされますが、iPhone では動かしていません。 |
| テスト | 🟡 | 588 件のユニットテストが macOS または Linux の `swift test` で通り、`tools/ios_lint.py` が Mac なしで構造、8 言語の表、契約を確認します。実機で動くテストはありません。 |
| インターフェース | 🟠 | SwiftUI の画面は macOS の CI でシミュレーター向けにビルドされますが、iPhone での実行はしていません。 |
| ハードウェア | 🟠 | iPhone や Apple Watch 上ではまだ動かしていません。アプリは模擬サーバーと模擬ウォッチを相手に、切断や障害も含めて端から端まで動きます（証拠：シミュレーター）。実機の iPhone とウォッチでの試験は未実施です。 |
| セキュリティ | 🟠 | 端末のロック、セッションの保管庫、証明書の信頼は Linux でテストした規則です。Face ID、キーチェーン、証明書の規則は実機では動かしていません。 |
| 連携 | 🟠 | ライブカメラと Firebase 経由のプッシュは試していません。サーバーとの接続と解析は共有の契約に対してテストしています。 |
| ドキュメント | 🟡 | 8 言語と変更履歴は最新です。 |

## 🎯 概要

* **サーバー自身のログインでサインイン：** 家のアドレス（自宅と外出先）、ユーザー名、パスワード。パスワードは HttpOnly セッションを作り、**記憶**にチェックした場合のみ保存されます（この iPhone のキーチェーン内、バックアップなし）。**viewer** ロールは閲覧のみで、変更するボタンはすべて無効です。
* **2 つのアドレス：** 自宅の Wi-Fi ではプライベートなアドレス、モバイルデータでは外出先用（ダイナミック DNS 名または VPN）。一方が応答しなければもう一方を試し、何が失敗したかを表示します。
* **端末ロック：** 警戒、解除、サイレンの消音、解錠などの重要な操作の前に Face ID、Touch ID またはパスコードを要求します（既定では Face ID / Touch ID がある場合のみオン）。オンにするとアプリを開くときにも要求します。管理者は必須にできますが、あなたの選択を下げることはできません。パスコードのない iPhone が締め出されることはなく、ロック画面には常にパスワードでのサインインがあります。任意（既定でオフ、警告付き）：保存したセッションは iPhone のロック解除中のみ読めます。
* **警戒と解除**：死角やノイズになる箇所を確認した上で行い、解除には PIN が必要です。確認すべき**警報**（バッジ付き）、**警報盤**（外出警戒・在宅警戒、解除、サイレン消音）と**履歴**、オン / オフできる**デバイス**（回路と重要機器は確認付き）。
* **アラームの詳細：** Android アプリと同じく、アラームの「詳細」ボタンで重大度、発生元、時刻、状態と、そのアラームが持つすべての事実がアプリの言語のラベル付きでシートに開きます（表は契約のもので、コアライブラリで読み込みます）。表に無い事実は届いたまま表示されます。
* **カメラ**はサーバー経由（アプリがカメラのパスワードを持つことはありません）：画面に見えている映像だけが動くグリッド、カメラを動かす十字キーと写真付きのフルビュー、途切れたときに待ち時間を延ばしながら再取得するストリーム。
* **通知を自分で選べます：** すべてを消音するか、音なしで表示します。重大度や種類ごとにオフにできます（重大なアラームは、すべてを消音するスイッチを除き、隠されません）。重大度ごと・種類ごとに自分の音声ファイルを選べ、再生ボタンで聞けます。アラームを読み上げる声（女性、男性、年齢、スタイル、速度、重大度の低い通知）も選べ、試し再生ボタンがあります。1枚の映像に2つのレンズがあるカメラは2つのウィンドウで表示されます。 通知はアプリを開いている間も表示されます（バナーと通知の音）。通知を隠す・消すために選んだ設定が引き続き優先されます。
* **アシスタント：** 文字コマンド（キーボードのマイクで音声入力可）と、設定で有効にした場合のみ（初期設定ではオフ）専用ボタンで話す音声コマンド。警戒と解除にはご本人に結び付いた確認が必要で、ロックの内側にあります。
* **証明書の信頼：** インストールの証明書の鍵を初回に記憶するか、Studio の QR コードでペアリングします。変更されると接続を拒否して通知します。
* **8 言語**（英語、スペイン語、ドイツ語、フランス語、イタリア語、日本語、中国語、ポルトガル（ポルトガル）語）を*その他 > 言語*で選択、または iPhone に従い、各画面にヘルプがあります。
* **フィールドノードの Bluetooth 設定とペアリングコード：** 「その他 > ノードを設定」は、広告しているノードを見つけ、ノードのユーザーでサインインするか設定コードで管理者を作成し、名前・Wi-Fi・アドレス・ブローカー・Bluetooth モードを設定します。その後ノードを再び探し、ネットワークに参加したか、できなかった理由を伝えます。ノードの QR コード（名前とサーバーのアドレスのみ、秘密情報なし）を表示し、カメラで読み取ります。Android アプリに準拠しています。ルールはテスト済みですが、無線とカメラは iPhone で試していません。
* **ノードの状態：** 「その他 > ノードの状態」（オペレーターと管理者）は、各ノードの報告（稼働時間、再起動の理由、メモリ、通信、最後のエラー）とサーバーが出した警告を、確認が必要なノードを先頭に表示します。
* **ノードの制御（管理者）：** 「その他 > ノード制御」は、1 つまたはすべてのノードの再起動、一時停止、再開、待機、識別、診断の要求、メンテナンスの開始と終了を行います。注意が必要な操作ではノード名の再入力が必要で、各ノードの行にどこまで進んだかが表示されます。設定や認証情報を消したり、ノードの電源を切ったりする操作はありません。
* **アプリ内のノード設定画面：** 「その他 > ノードを設定」は、ノード自身の Web ページ（ホームネットワーク上のアドレス、またはサーバー経由でどこからでも）を、そのノードに限定して開きます。ページからのファイル保存（設定のエクスポート）はまだ移植していません。サーバーがノードのパネルを専用のオリジンから配信する場合、アプリは使い捨てのチケットを取得してそこでパネルを開き、サーバーが求めれば本人確認を行います。
* **接続する端末とレーダーの平面図：** 「アラーム > 接続」はサーバーが見た端末とアプリを一覧し、「その他 > レーダー」は Studio で設計したサイトを 2D で描き、レーダーが追跡している人を表示します（Android アプリの 3D 表示はまだ移植していません）。
* **在宅状況と通知の写真（選ぶまでどちらもオフ）：** スイッチをオンにすると、外出時のリマインダーの円をまたぐときに、スマートフォンがサーバーへ「在宅」か「外出」という言葉だけを伝えます（場所がスマートフォンの外へ出ることはなく、サーバー側で「人ごとの在宅状況」オプションをオンにする必要があります）。別のスイッチは応答しなくなったカメラの通知に静止画を付け、写真はプッシュサービスを経由せず自分のサーバーに要求します。
* **通知の本文を隠す（選ぶまでオフ）：** 電話のロックを解除していても、通知には新しいお知らせがあることだけが表示されます。本文と画像はアプリを開くと見られます。警報の読み上げも、新しい通知があることだけを伝えます。アプリを閉じているときに届くプッシュは通知サービス拡張が処理し、アプリグループを含む署名が必要です。iPhone では未確認です。
* **スマートフォンから本体を更新（管理者）:** その他 > 本体を更新 は、サーバーとヘルパーが許可しているかを表示します（既定ではオフ。スイッチがオフの間は何も提示しません）。更新できるプログラムを一覧し、インストール済みと公開済みのバージョンを 1 回限りのプランとカウントダウン付きでプレビューし、プロジェクト名を入力したうえで、本人確認と管理者のワンタイムコードとともに実行します。ジョブの手順とログはリアルタイムで追え、サーバーの拒否理由はすべて分かりやすい言葉で表示されます。
* **サーバーの警戒モード（外出・在宅・夜間）:** サーバーで警戒モードが有効（Studio の 設定 > セキュリティ）のとき、状態画面の警戒ボタンがモードの選択画面を開き、モードを選んで警戒したり、切り替えたり、解除したりできます。何も割り当てられていないモードは確認を求め、守る範囲が狭いモードへの切り替えは解除と同じようにPINを求め、状態画面には適用中のモードが表示されます。解除状態からの警戒では、通常の警戒と同じく、先に警戒前の確認を行います。モードがオフならアプリはこれまでどおり警戒と解除だけを行います。 Android アプリに準拠しており、コードとテストは書かれていますが、コンパイルも iPhone での動作確認も行っていません。
* **管理者とオペレーター向けの太陽光、バッテリー、電力網:** その他 > 太陽光 には合計（太陽、消費、充電状態、系統）と、各インバーターとバッテリーの値、セル、カウンター、イベントログが表示されます。その他 > 電気 には系統入力、回路、切替スイッチ付きの直流バスが表示されます。その他 > バッテリーメンテナンス（管理者のみ）では、Pylontech バッテリーの簡単な操作を2段階で行います（ノードが確認し、画面が実行内容を正確に示し、シリアル番号を再入力した後にのみ書き込みます）。画面は数秒ごとに再取得し、その間隔は設定ファイルに保存されています。Android アプリに準拠しており、コードとテストは書かれていますが、コンパイルも iPhone での動作確認も行っていません。バッテリーの各モジュールは状態をアイコン・言葉・色で示し、すべてのセルを電圧とバーで表示します。故障時は穏やかに点滅し、「視差効果を減らす」が有効なら静止します。
* **天気、ネットワーク、ノード検索、サービス、セキュリティ:** その他 > 天気 は選んだ場所の天気（現在、次の1時間の雨、48時間、10日間、空気、花粉、太陽と月）をライブの雨雲レーダーとともに表示します。電話から出るのは場所の座標だけで、サーバーは関与しません。その他 > ネットワーク はインターネット、機器、停止、変更点を表示し、太陽光と電気の画面にはネットワーク上のノードを探すパネルがあります。その他 > サービス は稼働中かどうかを問わずプログラムとフィールドノードを一覧します。その他 > セキュリティ ではアカウントの第2要素、開いているセッション、サーバーから見た電話の状態を管理します（管理者は家への VPN と動的アドレスも扱えます。機器の秘密鍵は一度だけ表示され、保存されず、設定で許可しない限りコピーもできません）。太陽光、バッテリー、電気のアラームは詳細から該当の画面を開きます。Android アプリに準拠しており、コードとテストは書かれていますが、コンパイルも iPhone での動作確認も行っていません。
* **状態画面でシステム全体を確認、アラーム用のウィンドウ:** 状態画面は、ライブストリームのレーダーノードだけでなく、あらゆる種類のノード（レーダー、太陽光、電気、警報盤、壁パネル）を数え、タップするとそのヘルスが開きます。アラームが人の対応を待っている間は、アラーム画面以外のすべての画面の上にバナーが点滅し（重大なものは赤で速く、そのほかは琥珀色、端末が動きを減らす設定なら静止）、最も深刻なアラームと待機中の件数を示し、アラームを開く、バナーから確認する、別のアラームが来るまで閉じる、のいずれかができます。端末はプッシュ登録時にアプリの言語もサーバーへ伝えるため、通知はその言語で書かれます。Android アプリに準拠しており、コードとテストは書かれていますが、iPhone での動作確認は行っていません。
* **通知からカメラを開く、そしてウィジェットの準備:** カメラに関する通知（応答しなくなったカメラ、またはカメラが発した警報）には「カメラを開く」操作が付き、タップするとアプリがカメラの場所に移動し、そのカメラを全画面で表示します。ホーム画面のウィジェットが示す内容（警戒中・解除中・データなし）は8言語でコアに用意済みで、そのソースは Mac がターゲットとしてビルドするまで `docs/widget` に置かれています。Android アプリのタイルと同じく、表示してアプリを開くだけで、警戒も解除もしません。Android アプリに準拠しており、コードとテストは書かれていますが、iPhone での動作確認は行っていません。
* **信頼済みの電話、オンにするまでオフ:** 管理者が Studio で許可すると、その他 > 電話でロック のスイッチにより、電話は Secure Enclave の中にキーペアを作り（書き出しはできず、電話のロック解除中だけ使えます）、公開鍵の半分をサーバーに登録し、パスワードとコードを再び尋ねる代わりに、一度きりのチャレンジに署名してセッションを更新します。サーバーがもう知らない電話は自分の ID を忘れ、ロック中の電話は後でもう一度試し、スイッチをオフにするかサインアウトするとサーバーはその電話を忘れます。Android アプリに準拠しており、規則は偽のサーバーと偽の鍵でテストされ、Secure Enclave 自体は iPhone で試していません。
* **Apple Watch でのアラーム（既定ではオフ）:** アラームの音声の設定にあるスイッチで、あなたが見る通知（タイトルと本文のみ。非表示にした通知は送りません）を、ARMOR-WATCH の Apple Watch アプリを実行するペアリング済みウォッチに送ります。ウォッチではタップ 1 回でアラームを確認できます。iPhone はこの確認を、直前に自分が送ったアラートに対して 1 回だけ、自分のセッションで処理します。メッセージは ARMOR-WATCH の契約どおりで、Android アプリが Wear OS ウォッチに送るものと同じです。CI の Mac でテストされています。Apple Watch アプリはこのアプリの中に入っており（Xcode プロジェクトが埋め込み、CI が両方をシミュレーター向けにビルド）、実機のウォッチではまだ何も動かしていません。
* **折りたためる太陽光グラフ：** ソーラー画面は、ARMOR-SERVERが保存するバンク全体、各スタック、各バッテリーとそのセル、各インバーターの履歴を1時間から30日まで描きます。各セクションの開閉は端末が記憶します。CIでのビルドとテストのみで、iPhoneでは実行していません。

## 🧩 A.R.M.O.R. での役割

ARMOR-IOS-CONTROL は、[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) と [ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL) が使うのと同じ [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) への iPhone の窓口です。読み取りも命令もサーバー経由のみで、Android アプリと同じ契約を使います。

| 名前 | 方法 | 用途 |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | アプリが読み取り・命令するすべて。他とは通信しません |
| ARMOR-ANDROID-CONTROL | 同じコントラクト | `ios_lint.py` が、アプリが Android クライアントも呼ぶパスだけを呼ぶことを検査 |
| ARMOR-STUDIO | QR | 設置環境の証明書の鍵をペアリング |

## 🏛️ アーキテクチャ

<p align="center">
  <img src="images/architecture.svg" alt="ARMOR-IOS-CONTROL のアーキテクチャ：呼び出し元、内部、依存先" width="100%">
</p>

## 🔒 セキュリティと安全

| 脅威 | 対策 |
|---|---|
| 電話上のパスワード | *ログイン状態を保持* のときだけこの電話のキーチェーンに保存し、バックアップされません。セッションはサーバーの HttpOnly Cookie です |
| 電話が他人の手にあるときの重要な命令 | アーム、ディスアーム、サイレン停止、解錠などの重要な命令の前に Face ID、Touch ID またはパスコードを要求します。管理者は必須にできますが、選んだ水準を下げることはできません。パスコードのない電話が締め出されることはありません |
| 変更または偽造された証明書 | 設置環境の証明書の鍵は初回に記憶するか Studio の QR でペアリングします。変わると接続を拒否して知らせます |
| 平文で送られるパスワード | 平文 HTTP はプライベートネットワークまたはループバックのアドレスのみ（`NSAllowsLocalNetworking`）。それ以外は https が必要で、そうでなければアプリはパスワードを送りません |
| 電話上のカメラのパスワード | カメラはサーバー経由で、アプリにはカメラのパスワードも RTSP アドレスもありません |
| 閲覧者が何かを変更する | *閲覧者* ロールは見るだけで、何かを変えるボタンはすべて無効です。サーバーも再確認します |
| アシスタントが誤ってアーム・ディスアームする | 入力したコマンド（音声入力はキーボードのマイク）、または有効にした場合のみ音声コマンド（初期設定ではオフ）。アームとディスアームには、あなたに結び付いた確認が必要で、電話のロックの内側で行います |

権限のテキスト（Face ID、ローカルネットワーク）は 8 言語すべてにあります。ここにあるものは iPhone では一度も動いていません。Face ID、キーチェーン、証明書ルールは実機で未検証です。[docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) と [SECURITY.md](SECURITY.md) を参照してください。

## 🔌 インターフェース

これはクライアントです。ARMOR-SERVER の 81 のパスを呼び出し（`tools/ios_lint.py` が数え、Android クライアントも呼ぶことを検査）、カメラの MJPEG ストリームを独自のパーサー（`MjpegParser.swift`）で切り出します。

| 部分 | 設定内容 |
|---|---|
| 2 つのアドレス | 自宅 Wi-Fi ではプライベートアドレス、外出先のモバイル通信では動的 DNS 名または VPN のアドレスを使います。片方が応答しなければもう片方を試し、何が失敗したかをメッセージで伝えます（`Reach.swift`、`Connector.swift`） |
| カメラ | 画面に出ている映像だけが動くグリッド、カメラを動かすパッドとスナップショット付きの全画面表示、切れたら待ち時間を延ばしながら再要求するストリーム |
| プッシュ | 閉じたアプリにアラームが届くのはプッシュ（`Push.swift`、Firebase）経由のみで、サーバーでプッシュが有効かつ設置環境が自前の `GoogleService-Info.plist` を用意した場合に限ります。未検証です |

## ⚙️ 設定

| 名前 | 値 | 設定内容 |
|---|---|---|
| iOS | 16.0+ | 最低バージョン（`project.yml` で設定） |
| Xcode / Swift | 15+ / 5.9+ | アプリのビルド／テスト実行用 |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.2, 8 | アプリのバージョン（`project.yml` より） |
| `GoogleService-Info.plist` | プッシュ用 | 設置環境ごとのファイル。リポジトリには置きません |
| `pins_strict_chain` | on | サーバーのチェーンが、ペアリング時に保存した証明書そのものに（リンクごとの署名で）つながることも要求します。保存前のペアリングは通知付きで引き続き有効です。証明書ペアリングのパネルのスイッチでオフにできます |
| `scheme_memory` | オン | https で応答したホストには暗号化されていない http で何も送りません。設定でアドレスを変更するか保存した証明書を消去すると忘れます |

アプリ内：2 つのアドレス、*ログイン状態を保持*、電話のロック、言語（8 言語または電話に従う）は *その他 > 言語* にあります。

## 🚀 クイックスタート

**必要なもの:** アプリのビルドには Xcode 15+ と iOS 16+ の Mac、テストには Swift 5.9+（macOS または Linux）、検査には Python 3.11。

```sh
swift test                  # 588 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

Xcode プロジェクトは `project.yml` から XcodeGen で生成します。署名チームを選び、アプリアイコンを追加し、プッシュにはインストール専用の `GoogleService-Info.plist` を追加してください（リポジトリには保存しません）。[クライアントの境界](docs/CLIENT_BOUNDARY.md)を参照してください。

**Apple Developer アカウントなしの iPhone：** 手動ワークフロー *iOS unsigned build*（Actions > Run workflow）が、シミュレーター向けのアプリをビルドし、署名なしの IPA をまとめます。どちらもアーティファクトとして残り、実行の概要に SHA-256 が表示されます。IPA をダウンロードしてチェックサムを確認し、AltStore または Sideloadly（My Apps > + > IPA）で自分の Apple ID を使って自分で署名してください。署名は 7 日間有効で、同じツールから更新でき、この方法で署名したビルドではプッシュ通知は動作しません。実機の iPhone ではまだ何も実行していません。

## 🧪 テスト

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| テストファイル | テスト数 | 対象 |
|---|---|---|
| `ControllerTests.swift` | 15 | コントローラーのユースケース |
| `ClientTests.swift` | 15 | サーバーとの接続とその解析 |
| `LockTests.swift` | 12 | 電話のロック |
| `ModelsTests.swift` | 12 | サーバーから読むモデル |
| `ReachTests.swift` | 11 | 2 つのアドレスの選択 |
| `SecurityTests.swift` | 8 | セッション保管庫と証明書への信頼 |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | アドレス解析、MJPEG の切り出し、翻訳 |
| `ResponseLimitTests.swift` | 2 | アプリがサーバーから受け取る応答の最大の長さ |
| `SimulationScenarioTests.swift` | 18 | 模擬サーバーと模擬ウォッチを相手にしたアプリの端から端までの動作：サインイン、警戒、警報、ウォッチで確認した警報、切断と拒否 |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | 通知のカメラ操作、信頼済みの電話（偽のサーバーと偽の鍵による規則）、アラームウィンドウ |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | 本人確認をやり直すシートと、画像として描いて読み戻すペアリング QR コード（QR の 5 件は Mac が必要） |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | ノードの Bluetooth チャネル（フレーム、要求、設定コード、設定、SHA-256）とノードの状態 |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | ノードの制御、接続、ノードのページのアドレス、レーダーの平面図 |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | アラームポリシーとアラームコード |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | 太陽光、バッテリー、電力網、クライアントの呼び出し |

588 件のテストは実サーバーのデータで動きます。`tools/ios_lint.py` は Mac なしで通ります：Swift ファイル 120、8 言語の 1425 フレーズ、サーバーパス 81。実機で動くテストはありません。

## 🏗️ ビルドとリリース

Xcode プロジェクトは XcodeGen で `project.yml` から生成します。署名チームを選び、アプリのアイコンを `App/Resources/Assets.xcassets/AppIcon.appiconset` に、プッシュ用に設置環境の `GoogleService-Info.plist` を追加してください。Xcode でビルドしたことはありません。

## 🩺 トラブルシューティング

| 症状 | 原因 | 対処 |
|---|---|---|
| 接続が拒否され通知される | 設置環境の証明書の鍵が変わった | 意図して変えたなら Studio の QR で再ペアリング |
| どちらのアドレスも応答しない | アドレスの誤り、ネットワークなし、または自宅外への http（拒否：パスワードは平文で送りません） | 両方のアドレスを確認し、外出先では https を使う |
| `wrong_pin`、`pin_locked`、`pin_not_set` | サーバーが解除 PIN を拒否。アプリはコードをあなたの言語で表示します | PIN を入れ直すかロック解除を待つ。PIN は Studio で設定 |

## 📂 リポジトリの構成

<p align="center">
  <img src="images/repository-structure.svg" alt="ARMOR-IOS-CONTROL のリポジトリ構造" width="100%">
</p>

<details>
<summary>ツリーのテキスト版</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   アプリのルール：Swift パッケージ
├── App/                                 SwiftUI 画面と iPhone が必要な部分
├── Tests/                               588 件のテストと実サーバーのデータ
├── docs/                                このリポジトリのガイド
├── tools/                               共通の CI チェックとプロジェクトツール
├── .github/                             CI ワークフローと Issue・Pull Request のテンプレート
├── images/                              バナー、アイコン、この README の 2 つの図
├── NoticeService/                       設定時にプッシュの本文を隠すサービス
├── Radar/                               天気画面のレーダーページ
├── armor.project.json                   マニフェスト：バージョン、役割、成熟度、ビルドコマンド
├── CHANGELOG.md                         各バージョンの変更点
├── SECURITY.md SUPPORT.md LICENSE       セキュリティポリシー、サポート、ライセンス
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   貢献方法と行動規範
├── Package.swift                        Swift パッケージ：ArmorCore とそのテスト
├── project.yml                          XcodeGen：ここから Xcode プロジェクトを生成
└── .gitattributes .gitignore            Git の設定
```

</details>

## 🗺️ ロードマップと既知の制限

**現時点の既知の制限**

* iPhone では何も動いていません。SwiftUI 画面は Xcode でビルドしておらず、Face ID、キーチェーン、証明書ルール、ライブカメラ、通知の音、読み上げの声、Firebase のプッシュは未検証です。
* テスト済みなのはルール（`ArmorCore`）だけで、Linux 上のみです。
* アプリはバックグラウンドで監視しません。iOS では閉じたアプリがサーバーに問い合わせることはできません。

**今後**

* Xcode で画面をビルドし、iPhone で CM5 テストベンチに対してアプリを動かす。
* Face ID、キーチェーン、証明書ルール、ライブカメラ、プッシュを試す。

## 🌍 言語

README とテキストは、英語、スペイン語、フランス語、イタリア語、ドイツ語、中国語、日本語、ヨーロッパポルトガル語で提供されています。

## 🔗 関連プロジェクト

**A.R.M.O.R.**（Autonomous Radar & Multimodal Observation Range）は、独立したリポジトリで構成される境界セキュリティシステムです。各リポジトリは独自のバージョン、テスト、README を持ちます。ファミリーは次のとおりです：

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - メッセージのコントラクト、バリデーター、適合ベクトル、生成された型
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - 3 つのレーダーと独自の Web パネルを備えた ESP32-S3 向けフィールドノードのファームウェア
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - ソーラーインバーターとバッテリーのプロトコル、ゲートウェイノードのメッセージ
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - 電気ノード：メーター、系統の読み取り値のメッセージ、切り替えのルール
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - 警報ノードとパネル：ゾーン、警戒、遅延、サイレン、PIN。サーバーありでもなしでも動作
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - タッチパネル：壁面画面でのシステムの状態、警戒と確認応答、そして音声アシスタントの置き場
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - 太陽光タッチ画面：ARMOR-SERVER が把握するバッテリーとインバーター（実機の基板で動作。ネットワーク経由の更新は基板で未確認）
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - ローカルネットワーク：そのデバイス、インターネット、そして変化
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - 中央コーディネーター：テレメトリ、警報、デバイス、ソーラーの読み取り値、カメラ
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - Web コンソール：カメラ、レーダー、警報、太陽光エネルギー、2D/3D のサイトデザイナー
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - ライブの 2D/3D レーダーを備えた Android オペレータークライアント
* **ARMOR-IOS-CONTROL**（このリポジトリ） - iPhone オペレータークライアント
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - 最小のウォッチクライアント：アラーム通知とアラームの確認
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - 判断を説明し、決して作動させない視覚推論ポリシー
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - Jetson Orin NX 向けのカメラゾーン、マスク、検出ルール
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - 偽造できない確認つきのオフライン音声インテント
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - 筐体、電子回路、ベンチ受け入れマトリクス
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - デプロイ、CM5 テストベンチ、バックアップ、TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - 再現可能な障害を持つオフラインのテレメトリシミュレーター
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - エコシステム自身のリポジトリを検出、インストール、更新
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - アーキテクチャ、セキュリティのベースライン、機能マトリクス

## 📚 ドキュメント

* [クライアントの境界](docs/CLIENT_BOUNDARY.md)：クライアントがすることとしないこと、ビルド方法
* [機能マトリクス：何が証明され、何が証明されていないか](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [プロジェクトカタログ：バージョンと、リポジトリ同士の依存関係](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [このリポジトリの変更履歴](CHANGELOG.md)

## 🤝 コントリビュートとコミュニティ

* Pull Request の前に `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py` を実行してください。通る必要があります。[CONTRIBUTING.md](CONTRIBUTING.md) と[行動規範](CODE_OF_CONDUCT.md)を参照してください。
* README は 8 言語で提供され、ARMOR-DOCS のソースから生成されます。文面の変更はそちらで行います。
* コンポーネント間のメッセージの変更は ARMOR-COMMON から始めます。
* ビルドしただけのものを、ボード上で動いているかのように書かないでください。
* 脆弱性は非公開で報告してください：[SECURITY.md](SECURITY.md)。質問、アイデア、報告：electrohobby3d@gmail.com（[SUPPORT.md](SUPPORT.md)）。

## 👤 作者

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 ライセンス

GPL-3.0-or-later - [LICENSE](LICENSE) を参照してください。
