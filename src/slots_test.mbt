///|
test "slot_chords_json: キーで読んだ実音名とディグリーをスロットごとに返す" {
  inspect(
    @chord_language.slot_chords_json("| 2m7 57(b9)/2 | 1M7 |", "Eb"),
    content=(
      #|{"slots":[{"line":1,"start":2,"end":5,"text":"2m7","kind":"chord","parts":[{"name":"Fm7","degree":"IIm7","root":"F","suffix":"m7"}]},{"line":1,"start":6,"end":14,"text":"57(b9)/2","kind":"chord","parts":[{"name":"B♭7(♭9)/F","degree":"V7(♭9)/II","root":"B♭","suffix":"7(♭9)","bass":"F"}]},{"line":1,"start":17,"end":20,"text":"1M7","kind":"chord","parts":[{"name":"E♭M7","degree":"IM7","root":"E♭","suffix":"M7"}]}],"errors":[]}
    ),
  )
}

///|
test "slot_chords_json: グループ・空きパート・反復・NC・空の拍" {
  inspect(
    @chord_language.slot_chords_json("2m7-5 4-_-5-6 % NC _", "C"),
    content=(
      #|{"slots":[{"line":1,"start":0,"end":5,"text":"2m7-5","kind":"chord","parts":[{"name":"Dm7♭5","degree":"IIm7♭5","root":"D","suffix":"m7♭5"}]},{"line":1,"start":6,"end":13,"text":"4-_-5-6","kind":"group","parts":[{"name":"F","degree":"IV","root":"F","suffix":""},null,{"name":"G","degree":"V","root":"G","suffix":""},{"name":"A","degree":"VI","root":"A","suffix":""}]},{"line":1,"start":14,"end":15,"text":"%","kind":"repeat","parts":[]},{"line":1,"start":16,"end":18,"text":"NC","kind":"nc","parts":[]},{"line":1,"start":19,"end":20,"text":"_","kind":"blank","parts":[]}],"errors":[]}
    ),
  )
}

///|
test "slot_chords_json: 読めないスロットだけにエラーを付け、ほかは読む" {
  let json = @chord_language.slot_chords_json("1 8x 5", "G")
  assert_true(
    json.contains(
      "\"text\":\"8x\",\"kind\":\"error\",\"parts\":[],\"error\":{\"kind\":\"InvalidDegree\"",
    ),
  )
  assert_true(json.contains("\"name\":\"G\""))
  assert_true(json.contains("\"name\":\"D\""))
}

///|
test "slot_chords_json: 転調指示は文書順に効き、スロットにならない" {
  let json = @chord_language.slot_chords_json("1 [key: +2] 1 [bpm: 90] 1", "C")
  assert_true(json.contains("\"name\":\"C\""))
  assert_eq(json.split("\"name\":\"D\"").collect().length(), 3)
  assert_true(json.contains("\"errors\":[]"))
}

///|
test "slot_chords_json: 短調のキーと異名同音の綴り" {
  let json = @chord_language.slot_chords_json("1m b6 b7 7", "F#m")
  assert_true(json.contains("\"name\":\"F#m\""))
  assert_true(json.contains("\"name\":\"D\""))
  assert_true(json.contains("\"name\":\"E\""))
  assert_true(json.contains("\"name\":\"E#\""))
}

///|
test "slot_chords_json: 不正なキーは C で読んでエラーに積む" {
  let json = @chord_language.slot_chords_json("5", "H")
  assert_true(json.contains("\"name\":\"G\""))
  assert_true(json.contains("\"kind\":\"InvalidKey\""))
}
