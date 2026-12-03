extends Node
const QuizRules := preload("res://scripts/quiz/quiz_rules.gd")
const URL := "http://127.0.0.1:8766"
const PATH := "user://laptop_sharing.json"
## Publishing is local for the presentation build. The server API remains
## available for real sharing and can be re-enabled when the hosted flow is
## ready.
const LOCAL_PUBLISHING := true
var state: Dictionary = {"joins": {}, "outbox": []}
var sending := false
var base_url := URL

## Publication metadata is kept separately from the quiz files. This lets a
## published version stay fixed while the owner edits a new private draft.
func publication_for(library_id: String) -> Dictionary:
	var publications: Variant = state.get("publications", {})
	if typeof(publications) != TYPE_DICTIONARY:
		return {}
	var value: Variant = publications.get(library_id, {})
	return value.duplicate(true) if value is Dictionary else {}

func local_publication_for_id(id: String) -> Dictionary:
	var direct := publication_for(id)
	if bool(direct.get("local", false)) and str(direct.get("visibility", "")) == "public":
		direct["library_id"] = id
		return direct
	var publications: Variant = state.get("publications", {})
	if not publications is Dictionary:
		return {}
	for library_id: Variant in publications.keys():
		var publication: Variant = publications.get(library_id, {})
		if not publication is Dictionary:
			continue
		if not bool(publication.get("local", false)) or str(publication.get("visibility", "")) != "public":
			continue
		if str(publication.get("review_id", "")) == id:
			var found: Dictionary = publication.duplicate(true)
			found["library_id"] = str(library_id)
			return found
	return {}

func local_public_quizzes() -> Array:
	var output: Array = []
	var publications: Variant = state.get("publications", {})
	if not publications is Dictionary:
		return output
	for library_id: Variant in publications.keys():
		var publication: Variant = publications.get(library_id, {})
		if not publication is Dictionary or not bool(publication.get("local", false)):
			continue
		if str(publication.get("visibility", "")) != "public":
			continue
		var quiz := QuizLibrary.get_quiz(str(library_id))
		if quiz.is_empty():
			continue
		var questions: Array = quiz.get("questions", []) as Array
		output.append({
			"id": str(library_id),
			"library_id": str(library_id),
			"review_id": str(publication.get("review_id", "")),
			"title": str(quiz.get("title", "Untitled quiz")),
			"author": str(publication.get("author", current_user_name())),
			"count": questions.size(),
			"review_version": int(publication.get("review_version", 1)),
			"leaderboard_enabled": bool(publication.get("leaderboard_enabled", false)),
			"visibility": "public",
			"local": true,
		})
	return output

func library_id_for_review(review_id: String) -> String:
	if review_id.is_empty():
		return ""
	var submissions: Variant = state.get("submissions", {})
	if submissions is Dictionary:
		for library_id: Variant in submissions.keys():
			if str(submissions.get(library_id, "")) == review_id:
				return str(library_id)
	var joins: Variant = state.get("joins", {})
	if joins is Dictionary:
		for library_id: Variant in joins.keys():
			var join: Variant = joins.get(library_id, {})
			if join is Dictionary and str(join.get("review_id", "")) == review_id:
				return str(library_id)
	return ""

func remember_publication(library_id: String, review_id: String, visibility: String, leaderboard_enabled: bool, review_version: int, code := "") -> bool:
	if library_id.is_empty() or review_id.is_empty():
		return false
	var publications: Variant = state.get("publications", {})
	if not publications is Dictionary:
		state["publications"] = {}
	var previous: Dictionary = publication_for(library_id)
	var saved_code := str(code).strip_edges()
	if saved_code.is_empty():
		saved_code = str(previous.get("code", ""))
	var publication_map: Dictionary = state.get("publications", {}) as Dictionary
	publication_map[library_id] = {
		"review_id": review_id,
		"visibility": visibility,
		"leaderboard_enabled": leaderboard_enabled,
		"review_version": review_version,
		"code": saved_code,
	}
	state["publications"] = publication_map
	return SaveManager.write_json(PATH, state)

func publish_local(library_id: String, leaderboard_enabled := true) -> Dictionary:
	var quiz := QuizLibrary.get_quiz(library_id)
	if quiz.is_empty():
		return {"ok": false, "error": "Quiz could not be opened."}
	var questions: Array = quiz.get("questions", []) as Array
	if questions.size() < QuizRules.MIN_QUESTIONS_FOR_GAME:
		return {"ok": false, "error": "Add at least %d questions before publishing this quiz." % QuizRules.MIN_QUESTIONS_FOR_GAME}
	var previous := publication_for(library_id)
	var review_id := str(previous.get("review_id", ""))
	if review_id.is_empty() or not bool(previous.get("local", false)):
		review_id = "local-public-" + library_id
	var code := str(previous.get("code", ""))
	if code.is_empty():
		code = "QF-%04d" % (int(abs(library_id.hash())) % 10000)
	var publication := {
		"review_id": review_id,
		"visibility": "public",
		"leaderboard_enabled": leaderboard_enabled,
		"review_version": int(previous.get("review_version", 1)),
		"code": code,
		"local": true,
		"title": str(quiz.get("title", "Untitled quiz")),
		"author": current_user_name(),
		"owner_id": current_user_id(),
		"question_count": questions.size(),
	}
	var publications: Dictionary = state.get("publications", {}) as Dictionary
	publications[library_id] = publication
	state["publications"] = publications
	if not SaveManager.write_json(PATH, state):
		return {"ok": false, "error": "Could not save the local publication."}
	return {"ok": true, "local": true, "review": publication}

func update_local_publication(library_id: String, leaderboard_enabled: bool) -> bool:
	var publications: Variant = state.get("publications", {})
	if not publications is Dictionary or not publications.has(library_id):
		return false
	var publication: Variant = publications.get(library_id, {})
	if not publication is Dictionary or not bool(publication.get("local", false)):
		return false
	publication["leaderboard_enabled"] = leaderboard_enabled
	publications[library_id] = publication
	state["publications"] = publications
	return SaveManager.write_json(PATH, state)

func _ready() -> void:
	var saved: Dictionary = SaveManager.read_json(PATH)
	if saved.get("ok",false) and saved.get("data") is Dictionary:
		state = saved.data

func current_user_name() -> String:
	var username := str(Nav.user.get("username", "")).strip_edges()
	if not username.is_empty():
		return username
	var display := str(Nav.user.get("display_name", "")).strip_edges()
	return display if not display.is_empty() else "Player"

func current_user_id() -> String:
	return str(Nav.user.get("user_id", "")).strip_edges()

func api(path: String, method := HTTPClient.METHOD_GET, data: Dictionary = {}) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	# The server still accepts its legacy player header for compatibility, but
	# the client exposes one public player model and never offers role selection.
	var error := http.request(base_url + path,["Content-Type: application/json","X-Demo-Role: player","X-Demo-User: " + current_user_name(),"X-Demo-User-ID: " + current_user_id()],method,JSON.stringify(data) if method != HTTPClient.METHOD_GET else "")
	if error != OK:
		http.queue_free()
		return {"ok":false,"error":"Start the laptop sharing server and try again."}
	var reply: Array = await http.request_completed
	http.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok":false,"error":"Cannot reach laptop sharing. Start Start Sharing Server, then retry."}
	var parsed: Variant = JSON.parse_string(reply[3].get_string_from_utf8())
	if not parsed is Dictionary: return {"ok":false,"error":"The server returned an unreadable reply."}
	parsed["_status_code"] = int(reply[1])
	return parsed
func submit_quiz(id: String) -> Dictionary:
	var quiz := QuizLibrary.get_quiz(id)
	if quiz.is_empty(): return {"ok":false,"error":"Quiz could not be opened."}
	if QuizLibrary.is_shared({"id":id,"source":quiz.get("source","")}): return {"ok":false,"error":"This is a shared quiz. Edit a private draft to create your own revision."}
	var reply := await api("/reviews",HTTPClient.METHOD_POST,{"source_id":id,"author":current_user_name(),"title":quiz.title,"questions":questions_payload(quiz.questions),"parent_review_id":quiz.get("parent_review_id",""),"parent_source_id":quiz.get("parent_library_id","")})
	if reply.get("ok",false):
		if not state.has("submissions"): state["submissions"] = {}
		state["submissions"][id] = reply.review.id
		SaveManager.write_json(PATH,state)
	return reply

func leaderboard_name() -> String:
	var chosen := str(Nav.user.get("leaderboard_nickname", "")).strip_edges()
	if not chosen.is_empty():
		return chosen
	var display := str(Nav.user.get("display_name", "")).strip_edges()
	if not display.is_empty():
		return display
	var username := str(Nav.user.get("username", "")).strip_edges()
	return username if not username.is_empty() else "Player"

func join_quiz(code: String) -> Dictionary:
	var reply := await api("/join",HTTPClient.METHOD_POST,{"code":code,"display_name":leaderboard_name(),"nickname":leaderboard_name(),"user_id":current_user_id()})
	return _save_join(reply, "shared")
func join_public(id: String) -> Dictionary:
	var local := local_publication_for_id(id)
	if not local.is_empty():
		return _save_local_join(str(local.get("library_id", id)), local)
	var reply := await api("/public/"+id+"/join",HTTPClient.METHOD_POST,{"display_name":leaderboard_name(),"nickname":leaderboard_name(),"user_id":current_user_id()})
	return _save_join(reply, "public")

func join_public_for_library(library_id: String, review_id: String) -> Dictionary:
	if library_id.is_empty() or review_id.is_empty():
		return {"ok": false, "error": "This quiz is not linked to a public version."}
	var local := publication_for(library_id)
	if bool(local.get("local", false)) and str(local.get("review_id", "")) == review_id:
		local["library_id"] = library_id
		return _save_local_join(library_id, local)
	var reply := await api("/public/"+review_id+"/join",HTTPClient.METHOD_POST,{"display_name":leaderboard_name(),"nickname":leaderboard_name(),"user_id":current_user_id()})
	if not reply.get("ok", false):
		return reply
	var review: Dictionary = reply.get("review", {}) as Dictionary
	state.joins[library_id] = {"join_id":reply.get("join_id", ""),"code":review.get("code", ""),"review_id":review.get("id", review_id),"review_version":review.get("review_version",1),"author":review.get("author", ""),"origin":"public","visibility":"public","leaderboard_enabled":bool(review.get("leaderboard_enabled", false)),"user_id":current_user_id(),"display_name":leaderboard_name()}
	SaveManager.write_json(PATH, state)
	reply["library_id"] = library_id
	return reply

func _save_local_join(library_id: String, publication: Dictionary) -> Dictionary:
	var review_id := str(publication.get("review_id", ""))
	var join_id := "local-join-" + library_id
	state.joins[library_id] = {
		"join_id": join_id,
		"code": str(publication.get("code", "")),
		"review_id": review_id,
		"review_version": int(publication.get("review_version", 1)),
		"author": str(publication.get("author", current_user_name())),
		"origin": "public",
		"visibility": "public",
		"leaderboard_enabled": bool(publication.get("leaderboard_enabled", false)),
		"user_id": current_user_id(),
		"display_name": leaderboard_name(),
		"local": true,
	}
	if not SaveManager.write_json(PATH, state):
		return {"ok": false, "error": "Could not save the local join."}
	return {"ok": true, "join_id": join_id, "library_id": library_id, "local": true, "review": publication}

func rejoin_public(library_id: String) -> Dictionary:
	var joined: Dictionary = state.joins.get(library_id, {})
	var publication: Dictionary = publication_for(library_id)
	var review_id := str(joined.get("review_id", publication.get("review_id", "")))
	return await join_public_for_library(library_id, review_id)

func _library_for_join(join_id: String) -> String:
	for key: Variant in state.joins.keys():
		var joined: Variant = state.joins.get(key, {})
		if joined is Dictionary and str(joined.get("join_id", "")) == join_id:
			return str(key)
	return ""

func _save_join(reply: Dictionary, origin := "shared") -> Dictionary:
	if not reply.get("ok",false): return reply
	var review: Dictionary = reply.review
	var id := ""
	for entry: Dictionary in QuizLibrary.all():
		if str(entry.get("key",""))=="laptop-"+str(review.id) and not QuizLibrary.get_quiz(str(entry.id)).is_empty():
			id = str(entry.id)
			break
	if id=="": id = QuizLibrary.add(review.title,review.questions,"received","laptop-"+review.id)
	if id == "": return {"ok":false,"error":"Could not save this quiz. Please retry."}
	state.joins[id] = {"join_id":reply.join_id,"code":review.code,"review_id":review.id,"review_version":review.get("review_version",1),"author":review.author,"origin":origin,"visibility":review.get("visibility", ""),"leaderboard_enabled":bool(review.get("leaderboard_enabled", false)),"user_id":current_user_id(),"display_name":leaderboard_name()}
	if not SaveManager.write_json(PATH,state): return {"ok":false,"error":"Could not save the join details. Please retry."}
	reply["library_id"] = id
	return reply
func queue_result(id: String, attempt: String, data: Dictionary) -> bool:
	if not state.joins.has(id): return false
	var result := data.duplicate(true)
	result["join_id"] = state.joins[id].join_id
	result["attempt_id"] = attempt
	if not result.has("user_id") or str(result.get("user_id", "")).is_empty(): result["user_id"] = current_user_id()
	if not result.has("display_name") or str(result.get("display_name", "")).is_empty(): result["display_name"] = leaderboard_name()
	if not result.has("question_count"):
		var quiz := QuizLibrary.get_quiz(id)
		result["question_count"] = quiz.get("questions", []).size()
	var previous: Array = state.outbox.duplicate(true)
	var replaced := false
	for i in state.outbox.size():
		if state.outbox[i].get("attempt_id","")==attempt:
			if int(result.get("revision",0))<int(state.outbox[i].get("revision",0)): return true
			state.outbox[i] = result
			replaced = true
			break
	if not replaced: state.outbox.append(result)
	if not SaveManager.write_json(PATH,state):
		state.outbox = previous
		return false
	send_pending.call_deferred()
	return true
func send_pending() -> Dictionary:
	if sending: return {"ok":false,"error":"Results are already sending."}
	sending = true
	for result: Dictionary in state.outbox.duplicate(true):
		var payload := result.duplicate(true)
		# Godot JSON reads numeric counters as floats after an application restart.
		for key in ["correct","answered","score","recall_correct","recall_attempted","revision","duration_ms","question_count"]:
			if payload.has(key): payload[key] = int(payload[key])
		if payload.has("remaining_indices"):
			var indices: Array = []
			for value: Variant in payload.remaining_indices: indices.append(int(value))
			payload.remaining_indices = indices
		var reply := await api("/results",HTTPClient.METHOD_POST,payload)
		if not reply.get("ok",false) and int(reply.get("_status_code",0)) == 403:
			var library_id := _library_for_join(str(payload.get("join_id", "")))
			var rejoined: Dictionary = {"ok": false}
			if not library_id.is_empty():
				rejoined = await rejoin_public(library_id)
			if rejoined.get("ok",false):
				result["join_id"] = state.joins[library_id].get("join_id", "")
				payload["join_id"] = result["join_id"]
				reply = await api("/results",HTTPClient.METHOD_POST,payload)
		if not reply.get("ok",false):
			sending = false
			return reply
		state.outbox.erase(result)
		SaveManager.write_json(PATH,state)
	sending = false
	# A newer practice snapshot may have arrived while an older one was sending.
	if not state.outbox.is_empty(): send_pending.call_deferred()
	return {"ok":true}

func questions_payload(questions: Array) -> Array:
	var output:=questions.duplicate(true)
	for question: Dictionary in output:
		question["correct"]=int(question.get("correct",-1))
		if question.has("page"):question["page"]=int(question.page)
	return output
