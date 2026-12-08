# voice-memo-kit

ボイスメモ（音声ファイル）を**ローカル WhisperX で文字起こし → Claude で文脈校閲 → Markdown** にし、
その内容を Claude Code への入力（指示・思考・メモ）として使うための共通キット。
複数プロジェクトで同じスキルを共有し、キットを更新すれば全プロジェクトに反映される。

- 文字起こし: WhisperX `large-v3`（INT8 / CUDA）。単語整列は省略して高速化
- 固有名詞補正: プロジェクト別の辞書（JSON）で initial_prompt 予告＋誤認識置換の二段補正
- 校閲: Claude Code CLI（サブスクリプション容量内・追加課金なし）。校閲前の文と、辞書の置き換え前の文（置き換えがあったとき）も md 内に保持
- 出力: `<project>/voice_memos/transcripts/<録音日>_<元ファイル名>.md`（`output_root` で、PC にあるときだけ別のフォルダにできる）
- 任意: 何の話かの 1 行（`topic`）を Claude が付けて frontmatter に書く（既定は切）
- 任意: md を書き終えたら、設定したコマンドに md のパスを渡して走らせる（`on_complete`。既定は無し）。コマンドが md を動かしたら、移り先を `moved: <パス>` の行で知らせられ、`/voice-memo` はそこから読む

📝 紹介記事（入れ方・使い方を順に説明）: [ボイスメモをそのままClaude Codeの指示にするスキル｜note](https://note.com/trinity_nexus/n/n7ac7edfae794)

## 構成（Claude Code プラグイン・単一スキル構成）

```
voice-memo-kit/                 # = プラグインルート = スキルのベースディレクトリ
├── .claude-plugin/plugin.json  # プラグインマニフェスト（name / version）
├── SKILL.md                    # /voice-memo の手順: 文字起こし → 読込 → 「口述された入力」として解釈
├── transcribe.ps1              # ランチャー（-DataDir <dir> で venv 置き場を指定）
├── setup.ps1                   # venv 構築 or 既存 venv へのリンク
├── config.default.json         # 既定設定（パス・モデル・校閲・グローバル層）
├── scripts/                    # transcribe.py / engine.py / glossary.py / proofread.py
├── prompts/memo_proofread.md   # Claude 校閲プロンプト（レベルB）
├── requirements.txt            # venv 再現用（Python 3.13 の pip freeze 固定。GitHub の依存のグラフ・Dependabot が読む名前）
├── tests/                      # ユニットテストとランチャーのテスト（下の「開発」）
├── tools/measure/              # 測りの道具（実行時には使わない。docs/maintenance.md）
└── docs/maintenance.md         # 保守の手引き（手動で確かめること・見張っていること・測りの道具・保守の回の型）
```

スキルはプラグインルート直下の `SKILL.md` 1 つ（単一スキルプラグイン）なので、呼び出し名は名前空間なしの `/voice-memo`。
**単一スキルプラグインの呼び出し名はインストール先ディレクトリ名で決まる**（検証済み）ため、プラグイン名を `voice-memo` にしている
（リポジトリ名は `voice-memo-kit`、マーケットプレイス名は `howel-jp`）。

## インストール

```shell
/plugin marketplace add howel-jp/voice-memo-kit
/plugin install voice-memo@howel-jp
```

更新: `/plugin marketplace update howel-jp` → `/plugin update voice-memo@howel-jp`（`plugin.json` の `version` が上がったときだけ配信される）。

インストール後、コマンド一覧には `/voice-memo:voice-memo`（プラグイン名:スキル名）として表示される。`/voice-memo` と打てば前方一致で解決される。
初回実行時は venv 構築の案内（`setup.ps1`）が出る。venv は `~/.claude/plugins/data/voice-memo-howel-jp/.venv` に置かれ、プラグイン更新後も保持される。

開発中・ローカル試験は `claude --plugin-dir C:\Projects\voice-memo-kit`、または
`~/.claude/skills/voice-memo` をキットへのジャンクションにすると `voice-memo@skills-dir` として自動ロードされる
（この方式では `${CLAUDE_PLUGIN_ROOT}` 等の変数は展開されないが、ランチャーのフォールバック探索で動く）。

## セットアップ（venv、1 回）

WhisperX + CUDA の Python 環境（約 7GB）が必要。初めて `/voice-memo` を実行するとランチャーが venv 不在（exit 2）を報告し、
Claude が `setup.ps1` の実行を案内する。手動で行う場合:

```powershell
# a) 既存の WhisperX 入り venv にリンク（ダウンロードなし）
& "<plugin-root>\setup.ps1" -DataDir "<CLAUDE_PLUGIN_DATA>" -LinkTo "C:\path\to\existing\.venv"

# b) 新規構築（Python 3.13 / NVIDIA GPU / ffmpeg 前提）
& "<plugin-root>\setup.ps1" -DataDir "<CLAUDE_PLUGIN_DATA>"
# py ランチャーで 3.13 を選べないとき（pyenv で入れたときなど）は、python.exe を渡す
& "<plugin-root>\setup.ps1" -DataDir "<CLAUDE_PLUGIN_DATA>" -Python "C:\path\to\python3.13\python.exe"
```

`<CLAUDE_PLUGIN_DATA>` は `~/.claude/plugins/data/<plugin-id>/`（プラグイン更新をまたいで保持される）。
`-DataDir` を省略するとプラグインルート直下の `.venv` を使う。環境変数 `VOICE_MEMO_PYTHON` で Python を直接指定することもできる。

- Python は 3.13 だけ（0.11.0 から。#22）。`requirements.txt` は Python 3.13 で作った venv の `pip freeze` で、whisperx 3.8.5 が 3.14 未満を、
  固定した Pillow 13・filelock 4.3 が 3.11 以上を求める。0.10.0 までは 3.10 だった（3.10 は 2026-10 にセキュリティの修正を終えた）。
- `setup.ps1` は、何かを作る前に Python の版を確かめ、3.13 でなければ止まる（何も作らない）。py ランチャーは、求めた版が無いと
  別の版を返すことがある（3.13 を求めて 3.11 が返った PC がある）。そのときも止まるので、`-Python` で 3.13 の python.exe を渡す。
- `setup.ps1` は、venv が既にあれば作らない。既にある venv・`-LinkTo` でつないだ venv が 3.13 でなければ、WARNING を出してそのまま使う。
  キットの版を上げても、今の venv の中身は変わらない。

### venv を作り直す（Python 3.10 の venv から上げるとき）

0.10.0 までに作った venv（Python 3.10）は、そのままでも動くが、脆弱性の知らせのある古い部品（certifi・Pillow・nltk ほか）を持つ。
次の手で作り直す。今の venv は消さずに退かすので、新しい venv で困ったら戻せる（取り直しは要らない）。

```powershell
# 1. 今の venv を退かす（消さない）
Rename-Item "<CLAUDE_PLUGIN_DATA>\.venv" ".venv-py310"
# 2. 作る（約 7GB。pip のキャッシュにあるものはキャッシュから）。setup OK と cuda available: True が出れば成功
& "<plugin-root>\setup.ps1" -DataDir "<CLAUDE_PLUGIN_DATA>" -Python "C:\path\to\python3.13\python.exe"
# 3. /voice-memo を 1 回走らせる（同じ venv を使うほかのスキルがあれば、それも）

# 戻すとき: 新しい venv を退かし、古い venv の名前を戻す
Rename-Item "<CLAUDE_PLUGIN_DATA>\.venv" ".venv-py313-failed"
Rename-Item "<CLAUDE_PLUGIN_DATA>\.venv-py310" ".venv"
```

- 2 が `pip install failed` などで途中で止まると、できかけの `.venv` が残る。そのまま `setup.ps1` をやり直しても、venv があるとみなして入れ直さない。
  できかけの `.venv` を退かして（例: `.venv-broken`）から 2 をやり直す。
- `-LinkTo` でほかの venv につないでいる（`.venv` がジャンクション）ときは、1 で退かすのはつなぎだけで、つないだ先の venv は変わらない。
  つないだ先を使い続けるなら、その venv を Python 3.13 で作り直す。`VOICE_MEMO_PYTHON` で指している venv も同じ。
- 古い venv（`.venv-py310`、約 7GB）は、新しい venv でふだんのメモ（同じ venv を使うほかのスキルがあれば、それも）を起こして困らなければ、2 週間ほどたってから消す。

## 置き場（2 層構造）

```
<project>/voice_memos/          # プロジェクト層（カレントディレクトリ直下）
├── inbox/        # このプロジェクト向けの音声（git 管理外）
├── transcripts/  # 出力先。グローバル層の音声の transcript もここに出る（git 管理外。output_root があればその根の下）
├── processed/    # 処理済み音声の退避先（git 管理外。output_root があればその根の下）
├── glossary/     # 任意: プロジェクト固有の辞書 *.json（共有してよい）
└── config.json   # 任意: 既定設定の上書き

~/voice_memos/                  # グローバル層（PC 全体で共有、config の global_root）
├── inbox/        # どのプロジェクトにも属さない音声（スマホ同期の着地点など）
├── processed/
└── glossary/     # PC 共通の辞書（人名・常用語）
```

- 音声: プロジェクト inbox → グローバル inbox の順に**両方**処理（プロジェクト優先）。`--no-global` で無視
- 辞書: グローバル → `extra_glossary_dirs` → プロジェクト `voice_memos/glossary/` の順にマージ。同じ canonical は後の層（プロジェクト）が優先し、wrong_variants は和集合
- **プロジェクト共有の辞書を足す**（チームで管理している用語集を、ボイスメモ以外の用途と共用するとき）:
  ```json
  { "paths": { "extra_glossary_dirs": ["glossary"] } }
  ```
  `voice_memos/config.json` に書く。パスはプロジェクトルート基準（絶対パスも可）。既定の `voice_memos/glossary/` は常に有効で、ここに列挙した辞書が**追加**される
- `config.json` は `config.default.json` と同じキーの部分上書き（例: `{"global_root": "D:/memos"}`）

### 出力の置き場を別のフォルダにする（output_root）

文字起こしを、プロジェクトの外のフォルダ（例: 文字起こしを入れておく別の repo）に出したいときに使う。
`config.json` をチームで共有していても、そのフォルダを持たない PC では今までどおりの置き場に出る。

```json
{
  "output_root": {
    "candidates": ["${MY_NOTES_DIR}", "D:/notes-repo"],
    "transcripts": "transcripts",
    "processed": "audio"
  }
}
```

- `candidates`（根の候補）のうち、**この PC にある最初のフォルダ**を根にする。transcript は `<根>/<transcripts>`、プロジェクト層の音声の退避先は `<根>/<processed>` になる（根の下のフォルダは作る）
- 候補には環境変数（`$VAR`・`${VAR}`・Windows の `%VAR%`）と `~` を書ける。展開できない環境変数が残る候補と、無いフォルダの候補は飛ばす。相対パスはプロジェクトルート基準
- どの候補も無い PC では、**根を作らずに**既定の置き場（`paths.transcripts`・`paths.processed`）に出し、次の行を出す:
  ```
    [WARN] 置き場の根（output_root.candidates）が、この PC にどれもありません。根は作らずに、既定の置き場に出します
  ```
  `--out-dir` を渡したときは、md はそこに出るので、行の後半が `根は作らずに、音声の退避先は既定の置き場にします（md は --out-dir に出します）` になる
- `transcripts`・`processed` は根の下の相対パス（空・絶対パス・`..` は設定の誤りとして止める）
- 変わらないもの: 音声の受け箱（`paths.inbox`）、辞書、グローバル層（`~/voice_memos/processed/` に退避する音声は今までどおり）。`--out-dir` を渡せば、それが transcript の置き場になる
- md は `.` で始まる一時ファイル（`.<名前>.tmp`）に書いてから名前を変える。ほかの道具が、書きかけの md を読まない。書けなかったとき（容量・権限など）は、一時ファイルを消してから止まる
- どこに出るかは、ランチャーの出力の `transcripts=`・`processed  =` の行で分かる（`=` の後ろはパスだけ）。根を使うときだけ、続けて `output_root=<根>` の行が出る。`--list` は、対象の音声と置き場を出すだけで何もしない（終わりの知らせの設定があれば、その `[E]` の行も出す）
- 参照する環境変数のどれかが空の候補も飛ばす（`${EMPTY}/sub` がドライブの根の下を指さないように）

### frontmatter の録音の時刻と話題（recorded_at・topic）

- `recorded_at`: 録音の時刻（音声のファイルの更新時刻。時差つきの ISO 8601。例 `2026-01-02T03:04:05+09:00`）。`date` はその日付で、ファイル名の `<録音日>` と同じ
- `source`: 元の音声の名前。0.7.0 から JSON の文字列の形（`source: "memo.m4a"`）で書く（0.6.1 までは引用符なし）。名前の `#`・`[`・`&` などで、YAML として読む道具が読み違えないため
- `topic`（任意。既定は切）: 校閲の後に Claude を 1 回呼び、何の話かを 1 行（既定 30 字まで）にして、JSON の文字列の形で書く。校閲しないときは文字起こしから付ける。
  返しは 1 行にそろえる（ラベル・Markdown の印・全体を囲む括弧を外し、空白をそろえ、印字できない字を落とす）。
  付けられなかったとき（時間切れ・CLI のエラー・空の結果）は、`topic` を書かずに `topic_error`・`topic_error_detail` を書く（文字起こしは失わない）。
  プロンプトは `prompts/memo_topic.md`。入れるときは `config.json` に:
  ```json
  { "topic": { "enabled": true, "max_chars": 30 } }
  ```
  `"model"` を書かなければ、校閲と同じモデル。1 回だけ付けないときは `--no-topic`。本文は頭から 20,000 字までを渡す

辞書 JSON の書式:

```json
{
  "title": "プロジェクト用語",
  "entries": [
    {"canonical": "正式表記", "wrong_variants": ["観測された誤認識"], "notes": "読み方・注意"},
    {"canonical": "優先して予告したい語", "priority": true}
  ]
}
```

`priority`（任意）: `true` の語は、initial_prompt が Whisper の上限に収まらないとき優先して届ける（次の節）。JSON の `true` のときだけ効く（`"true"` の文字列や `1` は印にならない）。

### initial_prompt の長さと、届ける語の優先

辞書の canonical は、文字起こしの前に initial_prompt（`以下は本音声で言及される固有名詞の一覧です: 語、語、…。`）として Whisper に予告する（A）。
Whisper（faster-whisper 1.2.1）が使うのは initial_prompt の**後ろ 223 トークンだけ**で、それより前は黙って捨てられる。

- **目安: 223 トークン ≒ 前置きの文 24 トークン + 語およそ 25 語。語の長さで 18〜41 語**
  （英数の短い語 41、カタカナ 4 字 37、漢字の複合語 6〜7 字 20、英数を含む長い名前 12 字 18。合成の辞書で測った数。#4）。
- 届かない語も、置き換え（B）と校閲（C）には全部使う。届かないのは Whisper への予告だけ。
- どの語が届くか:
  1. 前置きの文と全部の語が 223 トークンに収まるとき: 全部届く（0.5.0 までと同じ文字列）。
  2. 収まらず、`"priority": true` の語が無いとき: 0.5.0 までと同じ文字列を渡す。届くのは辞書の後ろの方の語で、前置きの文と前の方の語が落ちる。
  3. 収まらず、`"priority": true` の語があるとき: キットが語を選ぶ。前置きの文を入れ、優先の高い順に 1 語ずつ、合わせて 223 トークンに入るなら入れる
     （入らない語は飛ばして次の語へ）。優先の順は、印の語 → 印の無い語。同じ印のうちでは辞書の後ろの方が先。優先の高い語ほど後ろに並ぶ。
     前置きの文に 24 トークンを使うので、届く語の総数は、印の無いときより数語減ることがある。印の語が多すぎて全部は入らないときは、
     印の語の中でも辞書の後ろの方が先に入り、入らなかった印の語は `届かない語:` の一覧で `（印）` が付く
     （`[WARN]` の行の末尾は `印の語のうち N 語は入りません`。N は入らなかった印の語の数）。
     どの語も 1 語で前置きの文と合わせて 223 トークンを超える（語 1 つが 200 トークンほど）ときは 1 語も入らず、prompt は空になる（ログは `届く 0/M 語`。M は辞書の語の数）。
- 「辞書の後ろの方」は、マージの順（グローバル → `extra_glossary_dirs` → プロジェクト。層の中はファイル名の順・書いた順）で後ろの方。
  なので印の無い語は、プロジェクト > extra > グローバルの順に届きやすい。ただし、グローバルの語をプロジェクトの層で書き直した語は、
  マージの順ではグローバルの位置（前の方）のまま。届けたいなら印を付ける。同じ canonical を後の層で書き直すと、印も後の層の項目に従う
  （後の層の項目に `priority` が無ければ、印は付かない）。
- ログ（文字起こしのたびにコンソールに出る。md には書かない）:
  ```
  [A] initial_prompt 113/223 トークン、届く 15/15 語
  [A] initial_prompt 620 トークン（Whisper が使うのは後ろ 223）、届く 28/78 語、届かない 50 語
    [WARN] initial_prompt が 223 トークンを超えるため、前置きの文と 50 語は Whisper に届きません（置き換えと校閲には使います）。…
    届かない語: …
  [A] initial_prompt 223/223 トークン（印の語を優先）、届く 31/78 語（うち印 20/20）、届かない 47 語
  ```
  トークン数は、モデルを読む前に、モデルと同じ `tokenizer.json`（モデルのダウンロードで HF のキャッシュに入るもの）で数える（ネットにはつながない）。
  モデルを一度もダウンロードしていない初回などで数えられないときは `[WARN] initial_prompt のトークン数を数えられません…` が出て、
  印の語を後ろに並べた全部の語を渡す（印が無ければ 0.5.0 と同じ文字列）。
- チャンクの出力: 文字起こしの後に `[A] チャンクの出力（数え直し）: 最大 129 トークン / 7 チャンク（1 チャンクの上限 224）` が出る。
  Whisper は 1 チャンク（音声を 30 秒までに分けた区切り）に 224 トークン（initial_prompt を使い切ると 221）までしか出せず、超える分は黙って切れる。
  200 トークンを超えたチャンクがあると `[WARN]`。数は文字起こしの文を同じトークナイザで数え直した目安で、Whisper が出したトークンの数とは少し違うことがある。

### 書き終えたらコマンドを走らせる（on_complete）

md を書き終えたことを、別の道具（記録の repo への取り込み、ほかの保管場所への写し、通知など）にすぐ知らせたいときに使う。
`voice_memos/config.json` に書く（既定は空で、何も起こさない）。パスは作り物:

```json
{
  "on_complete": {
    "command": ["node", "C:/path/to/tool.mjs"],
    "timeout_sec": 120
  }
}
```

- 走らせる時: 音声 1 つごとに 1 回。md を最終の名前で書き（`.` で始まる一時ファイルの名前を変えた後）、音声を退かした後（`--keep` なら退かさない）。
  md を書けなかった音声では走らせない。`--list` では走らせない。1 回だけ止めるときは `--no-on-complete`
- 渡すもの: `command` の後ろに、書いた md の絶対パスを 1 つ足して起こす（上の例なら `node C:/path/to/tool.mjs <md の絶対パス>`）。
  シェルを通さないので、パスの空白・引用で崩れない
- `command` は文字列の配列。最初の要素は実行ファイル（`node`・`python`・`powershell` など）で、名前だけか、パスで書く。
  - 名前だけ（`/`・`\` を含まない）のときは、PATH のフォルダだけで引く（Windows は PATHEXT の拡張子も試す）。カレントのフォルダや、ランチャーの python のフォルダは見ない。PATH に無ければ `[WARN] … 起こせません（FileNotFoundError: PATH に見つかりません: <名前>）`
  - `/`・`\` を含む相対パスはプロジェクトルート基準
  - 作業フォルダ（cwd）はプロジェクトルート。環境変数はそのまま渡し、標準入力は空にする
- Windows で起こすのは実行ファイル（`.exe`）だけ。`cmd` と `.bat`・`.cmd` などは起こさない（名前の末尾の空白と `.` を落としてから確かめる）。
  cmd.exe は md のパスの `&`・`%`・`^`（音声の名前から来る）をコマンドとして読みうるため。
  `npm` などのコマンドも中身は `.cmd` なので、`node` にスクリプトを渡す形にする。
  名前だけで書いて、PATH で `.bat`・`.cmd` が先に見つかるとき（例: バージョン管理の道具が置く `python.bat`）も断る。そのときは `.exe` の絶対パスを書く。
  引数をもう一度コマンドとして読む形（`powershell -Command`、`-File` の無い `powershell <スクリプト>`、`bash -c` など）も、同じ理由で使わない。
  PowerShell のスクリプトは `["powershell", "-NoProfile", "-File", "C:/path/to/tool.ps1"]`（`-File` の後ろの引数は、文字列のまま渡る）
- 引数に秘密（トークンなど）を書かない。`[E]` の行にコマンドの全部が出て、`/voice-memo` では Claude がその出力を読む。秘密は環境変数で渡す
- `timeout_sec`（既定 120、1 日 = 86400 まで）: 1 回の上限の秒。過ぎたら、起こしたプロセスとその子孫を止める（Windows は `taskkill /T /F`）。待つ間、次の音声の処理とランチャーの終わりが遅れる
- 重ね方は、ほかの設定と同じ（`config.default.json` に `voice_memos/config.json` を重ねる。`command` は丸ごと置き換わる）
- 形の誤り（`command` が 1 つの文字列・空の文字列を含む、`timeout_sec` が 86400 までの正の数でない など）は、文字起こしの前に `ERROR: 設定の誤り` と出して止まる（`--list` でも）
- コマンドが失敗しても、時間切れでも、起こせなくても、文字起こしは失敗にしない（終了コードと `完了: m/n 件` の行は変わらない）。ランチャーの出力に 1 行で出る:
  ```
  [E] 終わりの知らせ: md を書くたびに走らせます（上限 120 秒）: node C:/path/to/tool.mjs
  [E] 終わりの知らせ: exit 0（<出力の要点>）
    [WARN] 終わりの知らせのコマンドが失敗しました（exit 3: <要点>）。文字起こしは済んでいます
    [WARN] 終わりの知らせのコマンドが 120 秒で終わらないため止めました（<要点>）。文字起こしは済んでいます
    [WARN] 終わりの知らせのコマンドを起こせません（<理由>）。文字起こしは済んでいます
  ```
  1 行目は、設定があるとき、文字起こしの前に 1 回出る（`--list` でも出る。走らせはしない）。2 行目から下のどれか 1 行が、md ごとに出る。
  要点は、出力（失敗・時間切れのときは標準エラー出力を先に見る）の最後の空でない行（200 字まで。出力が無ければ付かない）。行ごとに、UTF-8 で読み、読めなければ Windows の既定のコードページで読む。
  起こした後、終わりを待つ途中でキットの側に例外が出たとき（まれ）は、子を止め、失敗の行の `exit 3: <要点>` の所に例外の型と文が入る
- md を動かす・名前を変えるコマンドは、**標準出力の最後の空でない行**を `moved: <新しい絶対パス>` にして、exit 0 で終わる（0.10.0 から）。
  キットはその行を読み、そこにファイルがあれば、`[E] 終わりの知らせ: exit 0（…）` の行の次に、移り先の行を出す。`/voice-memo` は、`->` の行の代わりにそのパスの md を読む:
  ```
  [E] 終わりの知らせ: exit 0（moved: C:/path/to/archive/2026-11-23_memo.md）
  [E] md の移り先: C:\path\to\archive\2026-11-23_memo.md
  ```
  - 移り先の行の `: ` の後ろはパスだけ（正規化した絶対パス）。要点（上の 1 行目の括弧の中）と違って、空白をまとめず、長さで切らずに読む
  - 見るのは、exit 0 で終わったときの標準出力の最後の空でない行だけ。途中の行、標準エラー出力、失敗・時間切れのときは見ない。
    `moved:` は小文字で、行の頭に書く（色の印、前後の空白、前の見えない字（BOM など）は外して読む。行の途中の `moved:` は読まない）。パスは引用符で囲まない。
    出力は UTF-8 か Windows の既定のコードページにする（UTF-16 は読めない）
  - 絶対パスでない（Windows ではドライブか `\\server\share` から書く）・そこにファイルが無い・パスが無い・見えない字が行の中に混じって `moved:` と読めない（UTF-16 で出したときなど）ときは、移り先の行の代わりに、次の行を出す。
    文字起こしは失敗にしない（終了コードと `完了: m/n 件` の行は変わらない）。`/voice-memo` は、`->` のパスに md があればそれを読み、無ければ利用者に聞く:
    ```
      [WARN] md の移り先（moved: の行）を使えません（ファイルがありません: <パス>）
    ```
  - `moved:` の行を出さないコマンド（写す・知らせるだけ）では、今までと同じ（移り先の行は出ず、`/voice-memo` は `->` の行の md を読む）
  - キットは、音声を退かしたときにも `  moved: <パス>` の行を出す（音声の退避先）。md の移り先は、この行ではなく `[E] md の移り先:` の行で知る
- チームで共有する `config.json` に書くと、それを使う全員の PC で、そのコマンドが走る（コマンドが無い PC では `[WARN] … 起こせません` の行が出るだけで、文字起こしは済む）

## 使い方

```powershell
# プロジェクトルートで（<plugin-root> はプラグインのインストール先）
& "<plugin-root>\transcribe.ps1" -DataDir "<CLAUDE_PLUGIN_DATA>"            # 両 inbox を全部処理
& "<plugin-root>\transcribe.ps1" -DataDir "<CLAUDE_PLUGIN_DATA>" "memo.m4a" # 指定ファイル
# オプション: --timestamps / --no-glossary / --no-global / --no-proofread / --no-topic / --no-on-complete / --keep / --device cpu / --project <dir> / --out-dir <dir>
# 対象と置き場を見るだけ（文字起こし・移動・フォルダの作成をしない）: --list
```

`-DataDir` を省略しても、ランチャーは `VOICE_MEMO_PYTHON` → `~/.claude/plugins/data/*voice-memo-kit*/.venv` → `<plugin-root>/.venv` の順に venv を探す。
Claude Code では `/voice-memo` を打てば、文字起こしから内容の解釈まで一連で行う。

## ほかのスキルとの約束（キットの関数）

ほかのスキル（例: MTG の録音を全文ログにするスキル、動画を切り抜き用に分析するスキル）は、`scripts/` を `sys.path` に足して、キットの関数を import している。
キットを更新しても使う側が黙って壊れないよう、次のものを約束する（`tests/test_kit_api.py` が、使う側と同じ呼び方で呼んで確かめる）。

- 呼び方（引数の名前・種類）と戻り値の型を変えない。足してよいのは**省略できる引数だけ**
- `import transcribe` は、プロセスの起動・外部への接続・重い import（torch・whisperx など）をしない

| 関数 | 呼び方 | 戻り値 |
|---|---|---|
| `glossary.load_glossary` | `(glossary_dir)`（無いフォルダ・`None` は空） | 語の `list[dict]` |
| `glossary.merge_glossaries` | `(*layers)`（後の層が優先） | `list[dict]` |
| `glossary.build_initial_prompt` | `(entries)` | `str`（語が無ければ空） |
| `glossary.apply_replacements_to_segments` | `(segments, entries)`（入力は書き換えない） | `(segments, log)` の組 |
| `transcribe.load_config` | `(project_root)` | 設定の `dict`（キットの既定に `voice_memos/config.json` を重ねたもの。dict は中まで重ね、キットの知らない最上位の項（ほかのスキルが自分の設定を書く項）もそのまま残す。`whisper` には `model`・`compute_type`・`language`・`batch_size`・`chunk_size` がある） |
| `transcribe.resolve_paths` | `(cfg, project_root)` | パスの `dict`（下の鍵） |
| `transcribe.load_merged_glossary` | `(paths, use_global)` | `list[dict]` |
| `engine.get_model` | キーワードだけ: `model_name`・`compute_type`・`language`・`device`・`initial_prompt` | モデル（同じ引数なら使い回す） |
| `transcribe.on_complete_settings` | `(cfg)`（読むのは `cfg["on_complete"]` だけ） | `(command, 上限の秒)` の組（`list[str]`・`float`）か `None`（無い・空） |
| `transcribe.run_on_complete` | `(md_path, command, timeout, project_root)`。`command` の後ろに md の絶対パスを 1 つ足して最後の引数にし、シェルを通さず、作業フォルダを `project_root` にして起こす（起こし方の全部は上の「書き終えたらコマンドを走らせる」） | ランチャーに出す 1 行の `str`（下の行の頭）。例外を送り出さない |
| `transcribe.run_on_complete_result` | `run_on_complete` と同じ（0.9.0 から） | `OnCompleteResult`（下の項）。例外を送り出さない |

`resolve_paths` の戻りの鍵: `glossary`・`extra_glossary_dirs`・`inbox`・`transcripts`・`processed`・`global_root`・`global_glossary`・`global_inbox`・`global_processed`・`output_root`・`output_root_missing`。

- `output_root` は使う根（無ければ `None`）。`output_root_missing` は、候補はあるのにこの PC にどれも無いとき `True`
- `cfg["output_root"]` を差し替えて呼ぶと、置き場の根の候補の解決（環境変数の展開・無い候補を飛ばす・根の外を断る）を、ほかの項にも使い回せる:
  `resolve_paths({**cfg, "output_root": 自分の項}, project_root)`。根があれば `transcripts`・`processed` がその下になり、
  どれも無ければ根は `None` で、`transcripts`・`processed` は既定のまま。`output_root` の鍵を外した cfg でも呼べる（既定の置き場が返る）。渡した cfg は書き換えない
- 差し替えは置き換えで、既定の `output_root` とは重ならない。`candidates` を書くなら `transcripts`・`processed` も書く（無ければ設定の誤り）

終わりの知らせの成否:

- `run_on_complete` の行の頭: 成功（exit 0）の行は `[E] 終わりの知らせ: exit 0` で始まり、それ以外（失敗・時間切れ・起こせない）の行は `  [WARN] `（空白 2 つの後に `[WARN]`）で始まる。
  0.8.0 向けに書いた使う側は、成功の頭で始まらなければ失敗とみなしている
- `run_on_complete_result` の項: `line`（`run_on_complete` と同じ 1 行）、`started`（起こせたか。起こした後にキットの側で例外が出ても `True` で、`False` ならコマンドは走っていない）、
  `timed_out`（上限を過ぎて止めたか）、`exit_code`（終わりの値。起こせない・時間切れ・終わりを待つ途中でキットの側に例外が出たときは `None`）、
  `ok`（`exit_code` が 0。行が成功の頭で始まるときと同じ）
- `run_on_complete_result` の md の移り先の項（0.10.0 から。上の「書き終えたらコマンドを走らせる」の `moved:` の行）:
  `moved_to`（コマンドが通り、`moved:` の行のパスにファイルがあったときの、正規化した絶対パス。それ以外は `None`）、
  `moved_line`（ランチャーに出す移り先の行。`moved_to` があれば `[E] md の移り先: ` + `moved_to`、`moved:` の行が使えなければ `  [WARN] ` で始まる行、`moved:` の行が無い・通らなかったときは空）。
  `line`（と `run_on_complete` の 1 行）は、`moved:` の行があっても変わらない
- 成否は `ok` で読む。値そのものの真偽（`if result:`）は、失敗でも真

設定の誤り: `resolve_paths`・`on_complete_settings` は `ValueError` を送り出す。その文は、設定の項の名前で始まる
（`output_root.transcripts`・`output_root.processed`・`on_complete`・`on_complete.command`・`on_complete.timeout_sec`）。
使う側は、頭に自分の項の名前を足して出せる（例: `meeting.on_complete.command は…`）。

## 開発

```powershell
# ユニットテスト（GPU・WhisperX 不要。純粋関数と、whisperx / Claude CLI をスタブ化したロジックを検証）
python -m unittest discover -s tests

# ランチャーの引数受け渡しテスト（Python を echo スタブに差し替え。--flags / 位置引数 / -DataDir の分離を検証）
powershell -NoProfile -File tests\test_launcher.ps1
```

測りの道具（`tools/measure/`）の使い方、手動で確かめること、見張っていること（保留）、依存を上げて venv を変える保守の回の型は [`docs/maintenance.md`](docs/maintenance.md) にまとめてある。

性能の目安（RTX 3060 Ti、large-v3 int8、273 秒の音声、2026-08-25 実測。校閲の行だけ 2026-10-24 の実測で、出どころは表の下）:

| 段階 | 所要 |
|---|---|
| torch + whisperx の import | 約 2.4 秒 |
| モデル読込（プロセス内で 1 回だけ。複数ファイルでは使い回す） | 約 15 秒 |
| 推論（VAD 含む） | 約 7〜8 秒 ＝ 実時間の 35〜40 倍 |
| Claude 校閲 | 1,000 字あたり約 25〜45 秒（45 分のメモ ≒ 12,600 字で、測った 1 回は約 7 分） |

校閲の時間は、Claude Code CLI 2.1.309・`claude-sonnet-4-6`・合成のメモの文で、2026-10-24 に 3 通りに測った:
1 回で校閲した 1,011・4,101・8,104 字で 1,000 字あたり 38〜42 秒（#4 の U4）、
12,638 字を 5 まとまりに分けて 1,000 字あたり 25〜45 秒・計 422 秒（#2 の C4）、
入った版のランチャーで約 1,820 字の 2 まとまりを 63・62 秒（#2 の C8）。同じ日の測りなので、日や混み具合で変わりうる。

推論は GPU で走っており、体感の待ち時間はモデル読込と校閲が主因。`float16` にしても推論は 7% 程度しか縮まらないため既定は `int8` のまま。

CPU のみでも動く（同条件の実測: i7-10700F でモデル読込 16 秒、推論 201 秒 ＝ 実時間の 1.4 倍）。GPU の無い PC では
`voice_memos/config.json` に `{"whisper": {"device": "cpu"}}` を書いておくと毎回 `--device cpu` を付けずに済む。

安全ガード: 校閲の結果が次のどれかに当たると使わず、校閲前の文字起こし（辞書の置き換え後）を本文にする。
frontmatter の `proofread: false` と、理由の `proofread_error`（補足は `proofread_error_detail`）で判別できる。

| `proofread_error` | 当たるもの |
|---|---|
| `empty` | 空の結果 |
| `too_short` | 入力の 60% 未満の長さ（要約・欠落の疑い） |
| `incomplete` | 一部が欠けた疑い: Claude CLI が 1 回の応答で返さなかった（JSON の `num_turns` が 1 でない）、段落（空行区切り）の数が入力より減った、または（分けて校閲したとき）入力は文の終わりで終わるのに校閲後がそうでない（切れたか、注記が足された） |
| `timeout` / `cli_error` / `error` | 時間切れ（1 回の呼び出しにつき 900 秒）/ Claude CLI のエラー / その他 |

長い文字起こし（3,000 字を超えるもの）は、3,000 字以下のまとまりに分けて順に校閲し、つなぐ
（45 分のメモ 1 回の校閲で、前の約 4 割が欠けたり、エラーで終わったりしたため。#2・#4）。

- 分け方: まとまりの数は ⌈字数 / 3,000⌉ を目安に、大きさをそろえる。境目は、段落の境目（前が文の終わり）→ 文の終わり →
  段落の境目 → 「、」・空白 の順に選ぶ。3,000 字以下の文字起こしは分けず、0.4.0 までと同じく 1 回で校閲する。
- まとまりごとに上の安全ガードを当てる。通らなかったまとまり（`empty` / `too_short` / `incomplete`、または CLI の `is_error`）は、
  2 つに分けて 1 回だけやり直す（時間切れと、CLI の終了コードのエラーはやり直さない）。
- それでも通らないまとまりがあれば、残りは校閲せず、本文全体を校閲前の文にする（`proofread: false`）。
  `proofread_error_detail` には何番目のまとまりかが前に付く（例: `まとまり 3/5: num_turns 3`）。

出力 md の `<details>`: 「校閲前（辞書の置き換え後）」は本文が校閲後のときだけ、「置き換え前（Whisper の出力）」は辞書の置き換えが 1 箇所以上あったときだけ付く（構成の詳細は `SKILL.md` §3）。

## ロードマップ

- **現在**: 個人スキル（ジャンクション）方式で運用
- **予定**: Claude Code プラグイン化（`.claude-plugin/plugin.json` とマーケットプレイス定義を追加し、
  `/plugin install` で導入・更新できるようにする。venv は `${CLAUDE_PLUGIN_DATA}` へ）
