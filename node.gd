extends Control

@onready var http_request: HTTPRequest = $HTTPRequest
@onready var question_text: RichTextLabel = $MarginContainer/VBoxContainer/QuestionBox/QuestionText
@onready var answer_text: RichTextLabel = $MarginContainer/VBoxContainer/AnswerBox/AnswerText

const API_URL := "https://chat.kiconnect.nrw/api/v1/chat/completions"
const ENV_PATH := "res://.env"
const QUESTION := "Sollten Studierende der Sozialen Arbeit etwas über die Entwicklung von Serious Games wissen?"

var api_key := ""

func _ready():
	http_request.request_completed.connect(_on_request_completed)
	question_text.text = QUESTION
	api_key = load_env_value("API_KEY")
	if api_key.is_empty():
		answer_text.text = "API_KEY fehlt in .env"
		return
	answer_text.text = "Antwort wird geladen..."
	send_chat_request(QUESTION)

func send_chat_request(prompt: String) -> void:
	var body := {
		"model": "openai-gpt-oss-120b",
		"messages": [
			{
				"role": "user",
				"content": prompt
			}
		],
		"temperature": 0.7,
		"max_completion_tokens": 1000
	}

	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer " + api_key
	]

	var json_body := JSON.stringify(body)

	var error := http_request.request(
		API_URL,
		headers,
		HTTPClient.METHOD_POST,
		json_body
	)

	if error != OK:
		answer_text.text = "Request konnte nicht gestartet werden: %s" % error

func load_env_value(key: String) -> String:
	if not FileAccess.file_exists(ENV_PATH):
		return ""

	var file := FileAccess.open(ENV_PATH, FileAccess.READ)
	if file == null:
		return ""

	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue

		var separator := line.find("=")
		if separator == -1:
			continue

		var env_key := line.substr(0, separator).strip_edges()
		if env_key != key:
			continue

		var value := line.substr(separator + 1).strip_edges()
		if value.begins_with("\"") and value.ends_with("\""):
			value = value.substr(1, value.length() - 2)
		return value

	return ""

func _on_request_completed(result, response_code, headers, body):
	var text:String = body.get_string_from_utf8()
	#print("Status: ", response_code)
	#print("Antwort: ", text)

	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		answer_text.text = "Keine gültige JSON-Antwort"
		return

	if parsed.has("choices"):
		var answer = parsed["choices"][0]["message"]["content"]
		answer_text.text = markdown_to_bbcode(answer)

func markdown_to_bbcode(markdown: String) -> String:
	var formatted := markdown
	formatted = formatted.replace("[", "\\[").replace("]", "\\]")

	var lines := formatted.split("\n")
	for i in range(lines.size()):
		var line := String(lines[i])
		if line.begins_with("### "):
			lines[i] = "[b]%s[/b]" % line.substr(4)
		elif line.begins_with("## "):
			lines[i] = "[font_size=24][b]%s[/b][/font_size]" % line.substr(3)
		elif line.begins_with("# "):
			lines[i] = "[font_size=28][b]%s[/b][/font_size]" % line.substr(2)
		elif line.begins_with("- "):
			lines[i] = "- %s" % line.substr(2)
		elif line.begins_with("* "):
			lines[i] = "- %s" % line.substr(2)

	formatted = "\n".join(lines)
	formatted = apply_inline_markdown(formatted, "**", "[b]", "[/b]")
	formatted = apply_inline_markdown(formatted, "__", "[b]", "[/b]")
	formatted = apply_inline_markdown(formatted, "*", "[i]", "[/i]")
	formatted = apply_inline_markdown(formatted, "`", "[code]", "[/code]")
	return formatted

func apply_inline_markdown(text: String, marker: String, open_tag: String, close_tag: String) -> String:
	var parts := text.split(marker)
	if parts.size() < 3:
		return text

	var result := String(parts[0])
	var opened := false
	for i in range(1, parts.size()):
		result += open_tag if not opened else close_tag
		result += String(parts[i])
		opened = not opened

	if opened:
		result += close_tag

	return result
