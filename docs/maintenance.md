# 保守の手引き（voice-memo-kit）

## この文書について

- 読む人: キットを保守する人（人でも AI でも）。キットを変える前、キットを更新した後、長いメモを録った後、依存を上げる・venv を変える保守の回の前に読む。
- 出どころ: プロジェクト [#3](https://github.com/howel-jp/voice-memo-kit/issues/3)（長い辞書・長いメモでも、固有名詞の予告と校閲が黙って抜け落ちない）の申し送り（[#12](https://github.com/howel-jp/voice-memo-kit/issues/12)。0.4.0〜0.6.1）。「保守の回」の節は [#28](https://github.com/howel-jp/voice-memo-kit/issues/28)（0.11.1。[#22](https://github.com/howel-jp/voice-memo-kit/issues/22) で踏んだ手順から作った）。
- Issue・PR の進め方は手順の正本に従う。この文書は、このキットに固有の「手で確かめること」「見張っていること」「測りの道具」「保守の回の型」だけを書く。
- この repo は public。ここにも Issue にも、利用者の辞書の語・メモの中身・私的なパスを書かない（数と合成の語だけ）。

## 手動で確かめること（次のフェーズへの申し送り）

ユニットテスト（`python -m unittest discover -s tests`）は、WhisperX・トークナイザ・Claude CLI をスタブにして形を固定している。
実際の録音・実際の CLI でしか分からないことを、機会があったときに手で確かめる。

| 何を確かめるか | どこで見るか | いつ | 書く先 |
|---|---|---|---|
| 45 分級の実際のメモが校閲されるか。置き換えがあれば、置き換え前の語が残るか | 出力 md の frontmatter の `proofread` がモデル名か。`<details>` の「置き換え前（Whisper の出力）」の節（置き換えが 1 箇所以上のとき） | 次に 45 分級のメモを録ったとき（持ち主） | #3 にコメント（数と「残った / 残らなかった」だけ） |
| 長いメモを `/voice-memo` で走らせたとき、Claude が前面の timeout で止められずに md まで進むか | SKILL.md §2 の `run_in_background` の手順どおりに進んだか。ランチャーの `transcripts=` の行のフォルダに md ができたか | 同上 | 同上 |
| 話題（`topic`）を入れたとき、実のメモで 1 行の話題が付くか。長さと形（名詞句・ラベルや括弧なし）が `prompts/memo_topic.md` の決まりどおりか。`output_root` の根がある PC と無い PC で、md の置き場が `transcripts=` の行と合うか | 出力 md の frontmatter の `topic`・`topic_error`、ランチャーの `transcripts=` の行 | 話題を入れて最初のメモを録ったとき（持ち主） | #14 にコメント（付いた数・付かなかった数と理由の語・字数だけ。話題の文は書かない） |
| 実のメモで `proofread_error: incomplete` が出たとき、誤検知か本当の欠けか | `proofread_error_detail`（段落の数・`num_turns`・末尾）と、校閲前の文の突き合わせ | 出たとき | 振り分けへ（下の注）。材料は detail の値と、誤検知か欠けかだけ |
| `[WARN] initial_prompt` が出たときに Claude が 1 行で伝えるか。`"priority": true` を付けて誤変換が減るか | ランチャーの出力と Claude の返事。印を付ける前後の誤変換の回数 | 辞書が 223 トークンを超えたとき | 同上（印の効き目は測っていない） |
| キットを更新した後に、meeting-transcript・clip-shorts が動くか | 2 つのスキルを 1 回ずつ動かす（どちらもキットの関数を import する。約束は README の「ほかのスキルとの約束」の 11 関数と、その節に書いた鍵・行の頭・誤りの文の頭） | キットの version を上げた後 | 同上（`tests/test_kit_api.py` が確かめるのは、約束した呼び方と戻り値の形だけ） |
| 終わりの知らせ（`on_complete`）を実の道具で入れたとき、道具が md のパスを受け取るか。時間切れのとき、道具が起こしたプロセスも止まるか | ランチャーの `[E] 終わりの知らせ` の行と `[WARN] 終わりの知らせ` の行。道具の側の受け取りの記録 | `on_complete` を最初に入れたとき（持ち主） | #16 にコメント（終わりの値と、受け取れた / 受け取れなかった数だけ。コマンドのパスは書かない） |
| README の校閲の時間の目安が、実のメモにかかった時間と合うか | ランチャーの `[C] まとまり k/n 完了（s 秒）` の行（k 番目 / n まとまり、s 秒）と字数 | 長いメモを録ったとき | 同上（合わなければ、下の「測りの道具」で測り直して README を直す） |
| 終わりの知らせのコマンドが md を動かす（`moved:` の行を出す）とき、`/voice-memo` が移り先の md を読むか | ランチャーの `[E] md の移り先` の行（使えなければ `[WARN] md の移り先` の行）と、Claude が読んだ md | md を動かす道具を `on_complete` に最初に入れたとき（持ち主） | #20 にコメント（移り先の行が出た数と、Claude が移り先の md を読めた / 読めなかった数だけ。パスは書かない） |

注:「振り分けへ」は、手順の正本の振り分けを通して行き先（既にある Issue への 1 行、起票、保留など）を決めること。
この手引きでは、起票するかを決めない（手順の正本と二重に決めない）。
人が見つけたときは、数だけを書いた Issue をこの repo に書けば、それが振り分けの入口になる
（行き先 (既にある Issue への 1 行か、その Issue のままか、など) は振り分けで決める）。

これまでの手元の数（どれも数だけ）: 0.4.0 の段落のガードと 0.5.0 の末尾の確かめで、手元の transcript 13 件のうち誤って捨てるものは 0 件だった（#8 の判断 1、#2 の判断 1）。ただし手元のメモは短く（3,000 字を超えるのは 2 件）、長いメモでの率は分かっていない。

## 見張っていること（保留）

今は直さず、再開の条件が来たら振り分けに戻すもの（手順の正本の振り分けの出口「保留」の置き場）。
- 条件が来たら、手順の正本のとおり振り分けに戻す（どこで扱うかは振り分けで決める）。条件がまだ来ていないものは、この節に残す。
- 振り分けの行き先が別の所（Issue など）に決まったら、その行き先にこの節から移したことを 1 行書き、この節からその項目を消す。
- 振り分けの結果がまた保留で、この節に置くときは、項目を消さず、再開の条件を書き直して残す（書き置きを黙って失わない）。

### Whisper の 1 チャンクの出力の上限（224 トークン）

- 何か: faster-whisper（ctranslate2）は、1 チャンク（VAD で 30 秒までに分けた区切り）に最大 224 トークン（initial_prompt を使い切ると 221）しか出さず、
  超える分は黙って切れる。prompt によらない。合成の密な音声では、出力の字数が元の 0.74〜0.75 になった。手元の実際のメモは
  1 チャンクの中央値 72 トークン（30 秒あたり最大 113）で、上限に約 2〜3 倍の余裕がある（[#4 の U3](https://github.com/howel-jp/voice-memo-kit/issues/4#issuecomment-6380600828)）。
- 再開の条件（[#3 の現在地 (2)](https://github.com/howel-jp/voice-memo-kit/issues/3#issuecomment-6380635953) の原文）:
  「実のメモの文字起こしで 1 チャンクの出力が 200 トークンを超えたことが分かったとき (T2 でチャンクごとの数をログに出せるようになったら、そこで見る)、
  または持ち主がチャンクの末尾の欠けに気づいたとき」
- 見え方: 0.6.0 から、トークナイザ（モデルと同じ `tokenizer.json`）が読めた回の文字起こしの後に、
  `[A] チャンクの出力（数え直し）: 最大 N トークン / M チャンク（1 チャンクの上限 C）` の行が出る。C は initial_prompt のトークン数で決まり、
  220 トークンまでは 224、221・222 トークンで 223・222、223 トークン以上（使い切り）で 221（`chunk_output_cap`）。
  200 を超えたチャンクがあると、続けて `[WARN] 1 チャンクの出力が 200 トークンを超えました…` が出る。0.6.1 から、SKILL.md §5 で Claude がこの `[WARN]` を利用者に 1 行で伝える。
  トークナイザが読めなかった回（例: モデルを初めてダウンロードした回。辞書があれば `[WARN] initial_prompt のトークン数を数えられません` が出る）には、
  どちらの行も出ない。なので、`[WARN]` が無いことだけでは、200 を超えていないとは言えない。
- 見つけたら: 振り分けに戻す（上のとおり）。材料は、`[WARN]` の行の数（チャンクの数・最大のトークン数）と、末尾が切れていたかだけ（メモの中身は書かない）。

### WhisperX の実行のたびに出る venv の警告

- 何か: WhisperX を動かすたびに、pyannote の `torchcodec is not installed correctly` の UserWarning と、Lightning の checkpoint の更新のメッセージが
  stderr に出る。前からある警告で、文字起こしの結果には効いていない（#1 の C1 の 2 回で、出力は期待どおり）。SKILL.md §2 は、stderr の警告を混ぜて扱わないように書いている。
  - torchcodec の警告の中身は `Could not load libtorchcodec`。挙げる原因の 1 つは FFmpeg の版（torchcodec 0.7 は FFmpeg 4〜7 に対応）で、
    #22 で確かめた PC の PATH の FFmpeg は 8.1.1 だった（原因の見込み。確かめてはいない）。キットと、同じ venv を使うスキルは、音声を読んでから
    メモリの波形で pyannote に渡すので、torchcodec の読み込みを使わない。
- これまでの振り分け: 元の再開の条件（[#3 の振り分けのコメント](https://github.com/howel-jp/voice-memo-kit/issues/3#issuecomment-6383515845) の原文
  「依存の更新 (requirements.lock.txt) をするとき、または警告がエラーになって文字起こしが止まったとき」）は、#22（Python 3.13 と lock の更新。0.11.0）で来た。
  #22 の振り分けは保留: 新しい venv でも同じ 2 つの警告が同じ数だけ出て、合成の音声の結果（キット・MTG の全文ログのスキル・切り抜きのスキル）は、
  古い venv と 1 字も違わなかった。
- 再開の条件（#22 で書き直した）: whisperx・pyannote.audio・torchcodec の版を上げるとき（[#23](https://github.com/howel-jp/voice-memo-kit/issues/23) が動いたときを含む）、
  FFmpeg を 4〜7 の版にするとき、または警告がエラーになって文字起こしが止まったとき。
- 見え方: ランチャーの stderr。
- 見つけたら: 振り分けに戻す（上のとおり）。依存の更新をするときは、その作業で一緒に扱うかを振り分けで決める
  （`requirements.txt` は、手順の正本の許容範囲の外（依存パッケージ）に当たる）。警告がエラーになって止まったときも、振り分けに戻す。

## 測りの道具（`tools/measure/`）

README の目安の数を出した道具。実行時（`/voice-memo`）には使わない。import しただけでは、重い import・プロセスの起動・外部への接続・CLI の呼び出しをしない
（`tests/test_measure.py` の `ImportSideEffectTest`）。

| 道具 | 測るもの | 使った所 |
|---|---|---|
| `synth.py` | 合成の辞書（語の長さ S/M/L/E と、混ぜたもの。`--priority-every N` で印）・メモ風の文・音声合成に読ませる文。同じ種なら同じ結果 | 下のすべての材料 |
| `make_tts.ps1` | 合成の文から Windows の音声合成で 16 kHz の wav を作る（パスは絶対パスで渡す） | #4 の U3、各 C8 |
| `prompt_tokens.py` | initial_prompt のトークン数と、後ろ 223 トークンに届く語の数（faster-whisper の `get_prompt` でも確かめる）。`real`・`dict` は数だけを出す | #4 の U1・U2、#1 の C1 |
| `prompt_budget.py` | 1 チャンクの出力の上限（ctranslate2 の `generate` を直に呼ぶ）と、キットの経路での影響 | #4 の U3 |
| `transcript_stats.py` | 手元の transcript の字数/分・トークン/30 秒（数だけ） | #4 の U4（45 分 ≒ 11,500〜12,600 字） |
| `proofread_timing.py` | 校閲の時間・CLI の呼び出しごとの記録・段落の欠け（`--call-claude` のときだけ CLI を呼ぶ） | #4 の U4、#2 の C4 |
| `timeout_wait.py` | 時間切れの後に `subprocess.run` が返るまでの待ちと、子孫のプロセス（`claude --call-claude` のときだけ CLI を呼ぶ） | #4 の U5 |

測り直すときの前提:
- 合成の文・合成の辞書・合成の音声だけを使う。`real`・`transcript_stats.py` で手元の辞書・transcript を数えるときも、出すのは数だけ。
- 道具には作業ツリーを渡さず、コミットの写しで走らせる（測ったコードとコミットが一致する）。写しは `git archive --format=tar -o <一時>\k.tar <commit>` の後に `tar -x -f <一時>\k.tar -C <空のディレクトリ>` で作る（パイプを使わない形。Windows PowerShell 5.1 では、`git archive` から `tar` へのパイプが tar の流れを壊す）。cwd は `CLAUDE.md` の無い場所。
- トークナイザ・faster-whisper・WhisperX を使うコマンドには、`HF_HUB_OFFLINE=1` と `PYANNOTE_METRICS_ENABLED=false` を付ける（ダウンロードしない。pyannote の利用の数を送らない。#6）。
- Claude CLI を呼ぶのは `--call-claude` を付けたときだけ（定額の枠を使う）。呼んだ回数を記録する。
- 結果には、測った日・コミット・CLI の版・モデルを添える。README の目安（利用者に見える値）を変えるときは、条件を変えて測り直してから（別の run・別の日・利用者と同じ起動）。

よく使うコマンド（`<K>` は写しのディレクトリ、`<PY>` は venv の python）:

```powershell
# 届く語の数（#4 の U1。トークナイザだけ、CLI 0 回）
<PY> -I <K>/tools/measure/prompt_tokens.py synthetic                      # 印なし
<PY> -I <K>/tools/measure/prompt_tokens.py synthetic --priority-every 4   # 印あり
<PY> -I <K>/tools/measure/prompt_tokens.py dict <辞書のディレクトリ>        # 辞書 1 つの数（数だけ）

# 校閲の時間（#2 の C4。12,638 字で CLI 5 回の見込み、やり直しを含めて最大 15 回。約 7 分）
<PY> -I -u <K>/tools/measure/proofread_timing.py --call-claude --sizes 12600 --seed 0 --timeout 900 --out-dir <dir> --label <label>

# 時間切れの後の待ち（#4 の U5 の (a)。代わりの子だけ、CLI 0 回）
<PY> -I -u <K>/tools/measure/timeout_wait.py stand-in --timeout 3 --sleep 20
```

README の目安の数と、その出どころ:

| README の数 | 出どころ |
|---|---|
| initial_prompt の後ろ 223 トークン | faster-whisper 1.2.1 の `get_prompt`（`max_length // 2 - 1`）。#4 の U1 で `get_prompt` を通して確かめた |
| 前置きの文 24 トークン、語の長さで 18〜41 語 | `prompt_tokens.py synthetic`（#4 の U1） |
| 1 チャンクの上限 224（使い切ると 221） | `prompt_budget.py mechanism`（#4 の U3。GPU と CPU の 46 行） |
| 3,000 字で分けて校閲する | #4 の U4・U6（1 回で返った出力トークンが字数の 3.5〜4.2 倍。読みの上限 32,000 に余裕を残す大きさ） |
| 校閲 1,000 字あたり約 25〜45 秒 | `proofread_timing.py`（#4 の U4、#2 の C4）と、入った版のランチャー（#2 の C8）。2026-10-24 |

## 保守の回（依存の上げと venv）

依存の部品の脆弱性の知らせに応えて、lock（`requirements.txt`）と手元の venv を上げ、動くことを確かめる回の型。
頻度は決めていない（知らせが来たとき、見張りの再開の条件が来たときなど）。

- 回ごとに Issue を 1 つ起こし、その Issue で手順の正本どおりに回す。計画・承認・独立レビュー・merge・本番での確認の進め方と、承認の形は手順の正本に従い、ここには写さない。
  `requirements.txt` は、手順の正本の許容範囲の外（依存パッケージ）に当たる。
- 手元の venv を変える手（下の 3）は、回の計画に手順・確かめ方・戻し方を書く。誰の OK の後に行うかは、回の Issue と手順の正本で決める。
- 下の 1〜6 は、回の計画と記録に書く順でもある。

`<データ>` はプラグインのデータのフォルダ（README の `<CLAUDE_PLUGIN_DATA>`）、`<PY>` はその venv の python（`<データ>\.venv\Scripts\python.exe`）。

### 1. 材料を読む

回の計画の「課題」に、数と部品の名と版で書く。

| | 読むもの | 読み方 |
|---|---|---|
| a | Dependabot の open の知らせ | `gh api repos/howel-jp/voice-memo-kit/dependabot/alerts -X GET -f state=open -f per_page=100 --paginate`（既定は 1 ページ 30 件）。部品ごと・深刻度ごとの数 |
| b | GitHub の勧告を、lock の全部品に直に照らす | 下の「勧告の照らし方」。a より多ければ b で決める（Dependabot の知らせは遅れて、一部だけ出ることがある。2026-12-08 に、filelock 4.2.12 に当たる審査済みの勧告 30 件に対し、知らせは 5 件だった。#28） |
| c | 依存のグラフが lock を読んでいるか | GraphQL の `dependencyGraphManifests` に `requirements.txt` が出るか（#22 のときは repo の設定で切られていた） |
| d | 見張り | label `watch` の開いた Issue と、この文書の「見張っていること」の、再開の条件。whisperx の縛り（#23）は、PyPI の JSON の API（`https://pypi.org/pypi/whisperx/json`、版ごとは `https://pypi.org/pypi/whisperx/<版>/json`）の `requires_dist`・`requires_python` を、正式の版（PyPI の先行版でない版）で読む。先行版は材料として書くだけ |
| e | 主な部品の新しい版 | whisperx・faster-whisper・ctranslate2・torch・pyannote.audio・transformers・huggingface-hub・torchcodec の、PyPI の最新の版と公開日。知らせの無い部品は上げない（下の 2）ので、縛りが緩んだかを見る材料 |
| f | Python | その minor のセキュリティの修正の終わり（Python の devguide の版の表）。同じ minor の新しい patch に Windows の installer があるか（セキュリティの修正だけの時期の minor は、源のコードしか配らない。例: 3.13.18 は 2026-12-08 の時点で源のコードだけ）。installer の無い patch は上げの材料にしない。次の minor に移れるかは、whisperx の `requires_python` で見る |
| g | 手元の venv | `<PY> -I -m pip freeze` が lock の部品の行と同じか（ずれ）、`<PY> -I -m pip check`、Python の版、入っているプラグインの版（`claude plugin list`） |

勧告の照らし方（#22 では、名の書き方の違いで Mako と Pillow の知らせを数え漏らした）:
- lock の部品ごとに `gh api -X GET advisories -f ecosystem=pip -f affects=<名>@<版> -f type=<種> -f per_page=100 --paginate`。版の `+cu126` は外す。
- 名は、lock の書き方・小文字・正規化（`-`・`_`・`.` をそろえる）・頭だけ大文字、で引く（`affects=` は大文字・小文字を区別し、同じ部品が別の書き方で別々に載っていることがある）。種は `reviewed`・`unreviewed`・`malware`。
- 取り下げ（`withdrawn_at` のあるもの）を除き、GHSA の ID で重ねて数える。
- 2 つ目の手は OSV（`https://api.osv.dev/v1/querybatch`、ecosystem は `PyPI`）。数は 2 通りで合わせる。

### 2. 上げる範囲を決める

- 上げる: 知らせのある部品で、縛り（whisperx などの `requires_dist`、Python の版）の中に直った版があるもの。
  版は、今当たっている勧告が全部直る版のうち、最初に直った版と同じ minor の中で、依存の信頼の基準の版の選び方の日数（公開からの日数）を満たす最も新しい版。
  それより新しく日数の足りない版は、この環境（Windows・キットとほかのスキルが使う機能）に当たる脆弱性の修正を含むときだけ選ぶ（基準の「脆弱性の修正は除く」は、このときに使う）
  （例: #28 では 4.3.0 で直り、日数を満たす最も新しい 4.3.2 を選んだ。4.3.3 は日数が足りず、足された修正は Unix だけだった）。
  足すのは、上げた部品が求めるもの（`pip check` が言うもの）だけ。
- 上げない: 知らせの無い部品（上げた部品が求めるときと、持ち主が決めたときを除く）。理由の言えない差分を増やさない（#22 の方針 2）。
- 縛りで上げられない: 見張りの Issue に、部品・件数・深刻度・直った版を 1 行足す。修正の無い critical があれば、依存の信頼の基準の赤信号として持ち主に上げる。
- minor・major の上げ: 配布元の changelog・release notes の、破る変更と取り除きを読み、計画に書く。
  上げた部品を誰が使うか（venv の中で求める部品と、キット・ほかのスキルが直に import するか）も書く。

### 3. venv の変え方（小さな上げ・大きな上げ）

| | 小さな上げ（venv の中で部品を入れ替える） | 大きな上げ（venv を作り直す） |
|---|---|---|
| 当たるとき | 次の全部: Python の版を変えない / 上げる部品が核の組（whisperx・faster-whisper・ctranslate2・torch・torchaudio・torchvision・torchcodec・pyannote.audio・transformers・huggingface-hub）でない / PyPI だけから取る wheel / `--no-deps` で入れて `pip check` が通る | それ以外 |
| PR の前の試し | venv を変えずに、上げる版を一時のフォルダに入れ、`PYTHONPATH` で前に置いて試す（重ね） | 一時の場所に使い捨ての venv を作って試す（#22） |
| merge の後 | 入れ替える。pip は上げない | README の「venv を作り直す」の手。今の `.venv` は `.venv-<前のキットの版>` に退かす |
| 戻し方 | 前の版の行で、同じ手で入れ替える | 名前を戻す（取り直しは要らない） |
| 古いもの | 残らない | 古い venv を消す時期を、見張りの Issue に置く（#27 の形）。消すのは持ち主 |

大きな上げの回では、lock を hash で固めるか（#25）と、`setup.ps1` の pip の固定（#26）を先に決める。

小さな上げの手（PowerShell）。`<R>` は、上げる行だけを `<部品>==<版> --hash=sha256:<wheel の sha256>` の形で書いた一時の要件のファイル
（sha256 は PyPI の JSON の API `https://pypi.org/pypi/<部品>/<版>/json` の `urls` の wheel の `digests.sha256`）:

```powershell
# PR の前: 重ね (<O> は空の一時のフォルダ。venv は変えない)
& <PY> -I -m pip install --isolated --no-deps --only-binary :all: --index-url https://pypi.org/simple --require-hashes --target <O> -r <R>
$env:PYTHONPATH = "<O>"     # 試しの間だけ。重ねのフォルダだけを置く (下の 4 の頭)。済んだら Remove-Item Env:PYTHONPATH
& <PY> -c "import importlib.metadata as m; d = m.distribution('<部品>'); print(d.version, d.locate_file(''))"   # 上げた版が <O> から来る (配布の名で引く。-I を付けると PYTHONPATH が効かない)
& <PY> -m pip check   # -I を付けない。重ねの版で照らす (No broken requirements found.)

# merge の後: 入れ替え
Get-Process python -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "<データ>\.venv\*" }   # 何も出ない (venv を使うプロセスが無い)
& <PY> -I -m pip freeze | Out-File -Encoding utf8 <一時>\freeze-before.txt   # 前の lock の部品の行と同じこと
& <PY> -I -m pip install --isolated --no-deps --only-binary :all: --index-url https://pypi.org/simple --require-hashes -r <R>
& <PY> -I -m pip check      # No broken requirements found.
& <PY> -I -m pip freeze     # 入った版の requirements.txt の部品の行と同じ

# 戻す: <R> を前の版の行にして、同じ install。freeze が freeze-before.txt と同じに戻る
```

- キット・meeting-transcript・clip-shorts のランチャーは、python に `-I`・`-E` を付けないので、子の python にも重ねが効く（#28 で確かめた）。
- PyPI の外（PyTorch の index）から来る部品は、小さな上げにしない（lock の `--extra-index-url` の写しから入ることがある。#25）。
- 上げた部品が新しい部品を求めるとき（上の 2 の「足すもの」）は、その行も `<R>` に足す。
- コンパイルした拡張を持ち、核の組が中で使う部品（numpy など）は、`pip check` では ABI のずれが見えない。小さな上げに入れるなら、下の 4 の 5 つの段で見る。
- `--isolated` は、利用者の pip の設定と `PIP_*` の環境変数（`-I` では消えない）が index を足す道を閉じる。

### 4. 試す

どれも合成の材料だけを使う。トークナイザ・WhisperX・pyannote を使うコマンドには `HF_HUB_OFFLINE=1` と `PYANNOTE_METRICS_ENABLED=false` を付ける（上の「測りの道具」の前提と同じ）。出力は一時のフォルダに書く。
上げる前の venv で走らせた出力を基準にし、上げた後（PR の前の重ね、merge の後の venv）の出力と突き合わせる。
どの回も（基準・重ね・merge の後）、`PYTHONPATH` は空か重ねのフォルダだけにして走らせ、もとの値は混ぜない（混ざると、回ごとに読む部品がそろわない）。
シェルを呼ぶたびに環境が戻る走らせ方もあるので、各シェルの頭で `Remove-Item Env:PYTHONPATH -ErrorAction SilentlyContinue`（重ねの回はその後に `<O>` を代入）とし、`[string]::IsNullOrEmpty($env:PYTHONPATH)` で真偽だけを確かめる（値は記録に出さない）。
`<K>` は試すコミットの写し（作り方は上の「測り直すときの前提」）。PR の前は PR の head、merge の後は merge の commit の写し。merge の後のキットの 2 つの段（下の 4 の 4）だけは、入った版のフォルダ（プラグインの更新で入ったもの）を `<K>` にする。

1. tests は `<K>` で走らせる: `<PY> -B -m unittest discover -s tests`（venv の python で走らせる。重ねの回は `PYTHONPATH` を置いたまま。PATH の `python` は venv と別のことがある）と `powershell -NoProfile -File tests\test_launcher.ps1`。
2. 上げた部品を直に動かす確かめ。何を呼ぶかは、回の計画に部品ごとに書く
   （例: filelock なら、錠を持つ間は別のプロセスが取れずに `Timeout` になり、放した後は取れる。Hugging Face の `WeakFileLock` で取って放す）。
3. 合成の音声（約 95 秒・2 話者の wav と、黒い画面を付けた mp4）を作る。文・音声合成の wav・無音は、#22 の試しの入力と同じ bytes になった（#28 で照らした）。
   声を低くする段は #22 の作り方が残っておらず、#28 で決めた:

   ```powershell
   # <A> は空の一時のフォルダ (<K> と同じく絶対パス)
   foreach ($s in 11, 12, 13, 14) {
       & <PY> -I <K>\tools\measure\synth.py tts --chars 110 --seed $s --out <A>\t$s.txt
       powershell -NoProfile -File <K>\tools\measure\make_tts.ps1 -TextFile <A>\t$s.txt -OutFile <A>\r$s.wav
   }
   foreach ($s in 12, 14) {   # 2 人目: 声を低くする (長さは変えない)
       ffmpeg -v error -y -i <A>\r$s.wav -af "asetrate=16000*0.85,aresample=16000,atempo=1/0.85" -c:a pcm_s16le <A>\p$s.wav
   }
   ffmpeg -v error -y -f lavfi -i anullsrc=r=16000:cl=mono -t 0.8 -c:a pcm_s16le <A>\sil.wav
   # <A>\list.txt: file 'r11.wav'・file 'sil.wav'・file 'p12.wav'・file 'sil.wav'・file 'r13.wav'・file 'sil.wav'・file 'p14.wav' の 7 行
   ffmpeg -v error -y -f concat -safe 0 -i <A>\list.txt -c copy <A>\conv.wav
   ffmpeg -v error -y -f lavfi -i color=c=black:s=320x240:r=10 -i <A>\conv.wav -shortest -c:v libx264 -pix_fmt yuv420p -c:a aac <A>\conv.mp4
   ```

   mp4 は、作るたびに映像のフレームの数が変わり、bytes ではそろわない（音声は同じ）。回の中では、1 つの mp4 を基準と上げた後で使い回す。

4. 5 つの段を、基準と上げた後で同じに走らせる:

   | 段 | 走らせ方 | 突き合わせるもの |
   |---|---|---|
   | キットの関数 | `<PY> -c` で `<K>\scripts` を `sys.path` に足し、`engine.transcribe_audio(<A>\conv.wav)` の区間を JSON に書く | 区間の `start`・`end`・`text` |
   | キットのランチャー | `<K>\transcribe.ps1 -DataDir <データ> <A>\conv.wav --project <空の一時のフォルダ> --out-dir <出力> --no-glossary --no-global --no-proofread --no-topic --no-on-complete --keep --timestamps` | 出力 md |
   | meeting-transcript | `media`（`conv.mp4`、2 話者。出力は一時のフォルダ） | 書きかけの全文ログ |
   | clip-shorts | `transcribe` と `diarize`（`conv.mp4`。出力は一時のフォルダ） | 書いたファイル（文字起こし・字幕・話者分離） |

   - meeting-transcript と clip-shorts の段には、辞書を読ませない引数・空の一時のプロジェクト・一時の出力先を付け、作業フォルダも空の一時のフォルダにする（引数の名は各スキルの手順書）。付けないと、利用者の辞書とプロジェクトの設定を読み、回ごとに入力がそろわない。
   - 段ごとに、終わりの値・秒・stderr の警告の数・Traceback の数も書く。警告は、上の「見張っていること」の venv の警告と照らす。
   - meeting-transcript の `media` は、起こしのキャッシュを利用者のホームに書く（出力の `media_work=` の行）。その回の試しが作った録画の ID のものだけを、中身を確かめてから消す（#22 では残した）。
5. Claude CLI（校閲・話題）は、既定で呼ばない（0 回）。校閲の道（子プロセス・Python の版）に触れる回だけ、合成の文で校閲を 1 回走らせ、呼んだ回数を書く。
6. 実のメモ・実の MTG でしか分からないことは、上の「手動で確かめること」の表に送る。

### 5. 版を上げ、プラグインを更新し、入った版を確かめる

- 版: lock と文書だけなら patch、Python の minor を変えるか venv の作り直しが要るなら minor。`.claude-plugin/plugin.json` と `.claude-plugin/marketplace.json` の 2 か所（`version` が上がったときだけ配られる）。
- merge の後: 今の版を控え（`claude plugin list`）、`claude plugin marketplace update howel-jp` → `claude plugin update voice-memo@howel-jp`。
  入った版のフォルダのファイルを、merge の commit の `git ls-tree -r` の全ファイルと bytes で照らす（#22 では 35 / 35）。
- プラグインの更新は venv を変えない（`setup.ps1` は venv があれば作らない）。venv の手（上の 3）は更新の後に行い、入った版の `requirements.txt` と照らす。
- ほかの利用者の venv も、プラグインの更新では変わらない。上げを利用者に知らせるか（どこに、どう書くか）は、回の計画で決める。
- 知らせ: Dependabot の知らせが fixed になったか。入った lock を、上の 1 の b の手で照らし直した数。

### 6. 記録する

- 回の Issue に、材料（1）・範囲と理由（2）・venv の手と前後の freeze（3）・試しの結果（4。段ごとの終わりの値・秒・基準と同じか、警告と Traceback の数、Claude CLI の回数）・入った版（5）を、数と部品の名と版で書く。
- 承認と持ち主の言葉は、回の Issue に書く（ほかの所に書いたときは、そのコメントの URL を引く）。
- 見張りの Issue には、照らした結果（来たか、来ていないか）を 1 行書く。
- 回の終わりに、一時のフォルダ（重ね・使い捨ての venv・合成の音声・試しの出力）を消し、消したことを書く。
- 書かないもの: 手元のパス（「プラグインのデータの venv」のように形で書く）・ユーザー名・辞書の語・メモの中身・ほかの repo の名と中身。
- 型どおりに回して困った所は、この節を直してから回の Issue を閉じる。
