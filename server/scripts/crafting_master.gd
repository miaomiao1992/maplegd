## A profession master's talk once its apprenticeship quest ([member NpcStringTalk.done_quest]) is done, as CW's
## Vicious, Francois, Mr. Thunder and Silas Irons do it (the user's live screenshots, 2026-10-30; docs/dialogue/208.md,
## 303.md, 503.md, 504.md): a menu of five questions in blue, each answered on one page with Next, which ends the chat
## (as recorded for Chrishrama, docs/dialogue/602.md; the screenshots stop at the answer). Before the apprenticeship
## the master says its String line ([NpcStringTalk], tagged TODO_DIALOG). Each master extends this with its lines.
class_name CraftingMaster
extends NpcStringTalk

## The menu's prompt, above the questions.
var prompt: String = ""
## The five questions, in menu order.
var questions: Array[String] = []
## The answer to each question.
var answers: Array[String] = []


func talk() -> void:
	if done_quest == 0 or get_quest_state(done_quest) != QuestRecords.State.COMPLETED:
		await super()
		return
	var text: String = prompt
	for index: int in questions.size():
		text += "\r\n#L%d#%s%s#l" % [index, "#b" if index == 0 else "", questions[index]]
	var choice: int = await ask_menu(text + "#k")
	if choice < 0 or choice >= answers.size():
		return
	await say(answers[choice], false, true)
