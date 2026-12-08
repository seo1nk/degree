///|
/// スロット(小節)ごとの実音コード名(v1.10)。
///
/// HTML ではなく文字のまま実音コード名がほしい呼び出し側(楽譜エディタの
/// 小節ごとのコード進行など)のための API。1 スロット = 1 小節の読み方、
/// ディグリーから実音への変換(chord_note_text)、転調指示の畳み込み
/// (KeyCursor)は、実音表示(parse_to_notes_html)と同じものを使う。
///
/// parse と違い、エラーは行ごとではなくスロットごとに付ける。読めない
/// スロットがあっても、ほかのスロットは読める(入力中のプレビュー用)。

///|
/// コード 1 つを、キーで読んだ実音名とディグリー表示にする
fn slot_part_json(node : ChordNode, key : KeyInfo) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["name"] = Json::string(chord_note_text(node, key))
  obj["degree"] = Json::string(chord_display_text(node))
  obj["root"] = Json::string(
    degree_note_name(key, node.degree, node.accidental),
  )
  obj["suffix"] = Json::string(chord_suffix_text(node))
  match node.bass {
    Some(b) =>
      obj["bass"] = Json::string(degree_note_name(key, b.degree, b.accidental))
    None => ()
  }
  Json::object(obj)
}

///|
/// スロット 1 つの JSON(位置は行内の文字位置。highlight_spans と同じ単位)
fn slot_json(
  pt : PosToken,
  line : Int32,
  kind : String,
  parts : Array[Json],
  error : ParseError?,
) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["line"] = Json::number(line.to_double())
  obj["start"] = Json::number(pt.col.to_double())
  obj["end"] = Json::number((pt.col + pt.text.to_array().length()).to_double())
  obj["text"] = Json::string(pt.text)
  obj["kind"] = Json::string(kind)
  obj["parts"] = Json::array(parts)
  match error {
    Some(e) => obj["error"] = e.to_json_value()
    None => ()
  }
  Json::object(obj)
}

///|
/// コードのトークン 1 つをスロットにする(グループ・NC を含む)
fn chord_slot_json(pt : PosToken, line : Int32, key : KeyInfo) -> Json {
  let tokens : Array[Token] = []
  let errors : Array[ParseError] = []
  if !parse_chord_token(pt, line, tokens, errors) {
    return slot_json(pt, line, "error", [], errors.get(0))
  }
  match tokens.get(0) {
    Some(NoChord) => slot_json(pt, line, "nc", [], None)
    Some(Chord(node)) =>
      slot_json(pt, line, "chord", [slot_part_json(node, key)], None)
    Some(ChordGroup(parts)) =>
      slot_json(
        pt,
        line,
        "group",
        parts.map(fn(p) {
          match p {
            GroupChord(node) => slot_part_json(node, key)
            GroupHold => Json::null()
          }
        }),
        None,
      )
    // parse_chord_token が true のときはコード系のトークンが 1 つ積まれている
    _ => slot_json(pt, line, "error", [], errors.get(0))
  }
}

///|
/// コード譜の本文(フロントマター・歌詞行・セクションは書かない)を、
/// スロットごとの実音コード名にして JSON 文字列で返す。
///
/// - key: "C" "F#" "Bb" "Am" など(parse_to_notes_html と同じ)。不正なら C で読み、errors に積む
/// - 転調指示 [key: 値] は文書順に効く。[bpm: 値] [time: 値] は読み飛ばす
/// - 小節線 | はスロットにならない
pub fn slot_chords_json(input : String, key : String) -> String {
  let errors : Array[Json] = []
  let start_key = match parse_key_name(key) {
    Some(k) => k
    None => {
      let e : ParseError = {
        kind: InvalidKey(key),
        position: None,
        line: None,
        token: None,
      }
      errors.push(e.to_json_value())
      { letter_idx: 0, alter: 0, minor: false, }
    }
  }
  let cursor = KeyCursor::make(start_key, start_key)
  let slots : Array[Json] = []
  for idx, raw in split_lines(input) {
    let line = idx + 1
    for pt in tokenize_line(raw) {
      match pt.kind {
        BarTok => ()
        RepeatTok => slots.push(slot_json(pt, line, "repeat", [], None))
        BlankTok => slots.push(slot_json(pt, line, "blank", [], None))
        DirectiveTok =>
          match parse_directive_token(pt.text) {
            Ok(KeyChangeTok(change)) => cursor.apply(change)
            Ok(_) => ()
            Err(e) =>
              errors.push(
                e.shift_position(pt.col).with_line(line).to_json_value(),
              )
          }
        ChordTok => slots.push(chord_slot_json(pt, line, cursor.current))
      }
    }
  }
  let obj : Map[String, Json] = Map([])
  obj["slots"] = Json::array(slots)
  obj["errors"] = Json::array(errors)
  Json::object(obj).stringify()
}
