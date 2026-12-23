# TeX Lens

Mac の画面から日本語・英語と数式を一緒にコピーするメニューバーアプリ。文章は原文のまま、数式は LaTeX として取り出します。

TeX Lens is a macOS menu bar app that copies Japanese and English text with equations as LaTeX. Recognition runs locally on Apple silicon.

## インストール / Install

Apple Silicon 搭載の Mac、macOS 14 以降、Xcode Command Line Tools が必要です。初回に約 1.43 GB のモデルと llama.cpp をダウンロードし、ビルドとテストを行います。

```sh
git clone https://github.com/kasaikenta/tex-lens.git
cd tex-lens
./scripts/install.sh
```

初回インストール時にログイン時の自動起動を有効にします。メニューバーから変更できます。

The installer builds and tests the app, installs it in `~/Applications`, and requests launch at login. You can turn this off in the menu bar. See [Build and test](#build-and-test) to try it without installing.

## 使い方

1. `~/Applications/TeX Lens.app` を起動します。ログイン時に起動する設定はメニューバーから切り替えられます。
2. **⇧⌘2** を押し、文章と数式をまとめてドラッグで囲みます。**Esc** または右クリックで取り消せます。
3. 「コピーしました」が表示されたら **⌘V** で貼り付けます。初回はモデルの準備に十数秒かかる場合があります。

メニューバーの「ショートカットキー」から「範囲を選択」（初期値 ⇧⌘2）または「クリップボードの画像を認識」（初期値 ⌥⇧⌘2）を選び、新しい組み合わせを押して「保存」します。⌘・⌥・⌃ のいずれかと英数字またはスペースを組み合わせます。⇧ も追加できます。「初期値に戻す」は選んだ操作だけに適用されます。ほかのアプリで使うキーは避けてください。

メニューバーの文字を囲んだアイコンから「認識結果を表示・編集…」を開くと、直近の画像とテキストを確認して再コピーできます。記号・添字・数値は原画像と照合してください。「数式のみ」は単独の式を数式区切りなしの LaTeX で取り出すモードです。認識中に別のものをコピーすると、そちらを保持します。

初回に求められたら「システム設定 → プライバシーとセキュリティ → 画面収録とシステムオーディオ録音」で **TeX Lens** を許可して再起動します。許可なしでも **⌃⇧⌘4** で選択範囲をクリップボードに撮影してから **⌥⇧⌘2** で認識できます。旧版 TeX Snip は同じ ⇧⌘2 を使うため同時起動は避けてください。

## Usage

Press **Shift–Command–2**, drag around a region, and press **Command–V** after the copy confirmation. Esc cancels. Use the menu to edit the last result, switch to formula-only output, open an image, or change launch at login.

## 認識精度と免責事項 / Accuracy and disclaimer

TeX Lens は認識結果の正確性を保証しません。特に小さな文字や複雑な数式では、符号、添字、指数、積分範囲などを誤って読み取ることがあります。論文や教材に使う前に、原画像と照合してください。保証と責任の範囲は [MIT ライセンス](LICENSE) をご確認ください。

TeX Lens is provided without warranty. OCR can misread signs, subscripts, exponents and integration limits, especially in small print or dense formulas. Check the output against the original before using it in a paper or teaching material. See the [MIT License](LICENSE) for warranty and liability terms.

## プライバシー / Privacy

- **画面の取得**　範囲選択を始めると、ScreenCaptureKit で各ディスプレイの静止画を取得します。OCR に渡すのは選択範囲だけです。画像ファイルやクリップボードから読み込んだ場合は、その画像を認識します。
- **ローカル処理**　初回セットアップでモデルと実行環境をダウンロードします。認識時は Mac 上で GLM-OCR をオフライン実行し、TeX Lens が画像や認識結果を外部サーバーに送信することはありません。処理中は匿名の一時ファイルを使い、直近のプレビューと結果をメモリに保持します。アプリに撮影履歴は残りません。
- **クリップボード**　コピーした内容は、macOS のユニバーサルクリップボードや他のアプリによって別の端末に同期されたり、履歴に保存されたりすることがあります。機密資料を扱う前に同期と履歴の設定をご確認ください。

- **Capture.** When you start a selection, ScreenCaptureKit takes a snapshot of each display. Only the selected region goes to OCR. If you open an image or use the clipboard, OCR processes that image.
- **Local processing.** Setup downloads the model and runtime. During recognition, TeX Lens runs [GLM-OCR](https://huggingface.co/zai-org/GLM-OCR) locally through llama.cpp in offline mode. It does not upload images or results. It uses an anonymous temporary file during processing and keeps the latest preview and result in memory without maintaining a capture history.
- **Clipboard.** Universal Clipboard can sync copied content to other devices. Clipboard managers may also save or sync it. Check these settings before copying confidential material.

## Build and test

Apple Silicon, macOS 14+ and Swift Command Line Tools. Initial setup downloads the [Q8 model and projector](https://huggingface.co/ggml-org/GLM-OCR-GGUF) (1.43 GB total) to `~/Library/Application Support/TeX Lens/GLM-OCR` and [llama.cpp b13665](https://github.com/ggml-org/llama.cpp/releases/tag/b13665) to `build/`. SHA-256 checks are in `scripts/setup.sh`.

```sh
./scripts/install.sh                # First installation, including tests
# Or build and test without installing
./scripts/setup.sh
./scripts/test.sh
```

Quit before replacing an installed build. Local ad hoc signatures can change on rebuild. If permission stops working, remove just TeX Lens from the Screen Recording list and add the installed app again. Recheck the login toggle after an update.

Run `./scripts/test.sh "$HOME/Applications/TeX Lens.app"` to test the installed runtime with a private pasteboard. Run `./scripts/test-page.sh` for a white test page with Japanese, a Gaussian integral and English. Press ⇧⌘2 and drag across all three lines. Verify the text, both limits, the exponent and the square root. Press ⇧⌘2 again and Esc to check cancellation. Esc in the test page closes it.

Selection geometry and the single-equation fixtures were adapted from the existing local TeX Snip prototype.

## ライセンス / License

TeX Lens は [MIT ライセンス](LICENSE) で公開しています。別途ダウンロードするモデルと実行環境には、それぞれの配布元の利用条件が適用されます。

TeX Lens is released under the [MIT License](LICENSE). The separately downloaded [GLM-OCR model](https://huggingface.co/ggml-org/GLM-OCR-GGUF) and [llama.cpp runtime](https://github.com/ggml-org/llama.cpp) remain subject to their respective terms.
