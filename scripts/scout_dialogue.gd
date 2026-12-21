extends RefCounted
## All scout dialogue. Plain text tables: no AI, no network. Tokens like {nest} are filled from the game state.

const LINES = {
	"hostile": {
		"open": [
			"Who gave you permission to settle here?",
			"Your territory markings don't impress me.",
			"Hoarding wood, are we? Planning something?",
			"Stop right there. What exactly are you building?",
		],
		"engage": [
			"Hmph. And how many mouths does that nest of yours feed?",
			"Your boundary posts look flimsy. Who's protecting this place?",
			"Tell me about your pack. How many of you are there?",
			"I'm only checking you aren't hiding anything valuable.",
		],
		"offer": [
			"Actually, I could use some of those resources. Interested in trading?",
			"Fine. I'll make you a deal. Don't get used to it.",
		],
		"accepted": ["...Fair enough. That's a decent swap.", "Hmph. A deal's a deal."],
		"declined": ["Your loss. Don't expect another offer.", "Wasting my time."],
		"dismissed": ["Fine. I'm leaving. But I'll be watching.", "Tch. Don't think this is over."],
		"ignored": ["Ignoring me? Bold. Very bold.", "You'll regret that."],
		"wrap": ["I've seen enough. I'm leaving."],
		"negotiate_ok": ["Hmph. A little more, then. Don't push it."],
		"negotiate_fail": ["That's my price. Take it or leave it."],
		"no_trade": ["You've nothing I'd want. Pathetic."],
	},
	"friendly": {
		"open": [
			"Hello there! Your farm is looking wonderful!",
			"Good day, neighbour! Mind if I say hello?",
			"What a lovely nest you're building. {nest}% already!",
			"Would you like some help gathering supplies?",
		],
		"engage": [
			"Your crops look lovely. Do you water them at a special time?",
			"If you ever need an extra pair of hands, just ask!",
			"I really admire how tidy your territory is.",
			"Let me give you a tip: leaves keep best if you bring them to the nest quickly.",
		],
		"offer": [
			"I've got spare supplies. Would you like to trade?",
			"I think I have a fair trade for you!",
		],
		"accepted": ["Wonderful! Thank you!", "Pleasure doing business with you!"],
		"declined": ["Oh, you don't want to trade? That's disappointing.", "Oh. Right. Maybe another time."],
		"dismissed": ["Of course! Lovely to meet you. See you again!", "No trouble at all. Take care!"],
		"ignored": ["Oh... that was a bit rude.", "I only wanted to say hello..."],
		"wrap": ["Oh, look at the time! It was lovely chatting."],
		"negotiate_ok": ["Hmm, since it's you. A little extra, then!"],
		"negotiate_fail": ["I'm already being generous. That's my best offer!"],
		"no_trade": ["Oh dear, nothing we can swap right now. Next time!"],
	},
	"neutral": {
		"open": [
			"Oh! Hello. Do you mind if I ask you something?",
			"How many leaves did you use to build that nest?",
			"Why did you plant your crops over there?",
			"Have you considered moving your boundary posts?",
		],
		"engage": [
			"Interesting! And why wood and not stone?",
			"Sorry, one more question. Actually, I've got three more.",
			"Does the scent trail ever get tiring to follow?",
			"How long did it take to grow that crop?",
		],
		"offer": [
			"I might have something to trade, if you're interested.",
			"Would a swap help? I could spare a little.",
		],
		"accepted": ["Great, thanks! That's useful.", "Good swap. Now, another question..."],
		"declined": ["Oh, okay. No harm in asking.", "Fair enough. Where was I?"],
		"dismissed": ["Right, right. I'll let you get on. Sorry for the questions!", "Sure. Back to your work, then."],
		"ignored": ["Hello? ...Huh. Odd.", "Well, that was abrupt."],
		"wrap": ["Oh, I've been talking forever. I should go."],
		"negotiate_ok": ["Hm, fine. A tiny bit more."],
		"negotiate_fail": ["I think that's fair as it is."],
		"no_trade": ["I don't see anything that would work. Maybe later."],
	},
}

# Random mood swings, for trivial reasons (a light nod to scent-sensitive Omegaverse moods).
const SWING_UP = [
	"Sorry, I've suddenly woken up in a wonderful mood.",
	"Something smells delicious today. I'm feeling great!",
	"Hormones, you know. I'm in a lovely mood all of a sudden!",
]
const SWING_DOWN = [
	"Ugh, my scent-sense is acting up. Everything irritates me today.",
	"Sorry, I'm having a bad day. Don't take it personally.",
	"Something's put me in a foul mood all of a sudden.",
]

# One line for each of the six attitude changes
const SHIFT = {
	"hostile>friendly": "...You know what? You're not so bad. Thank you!",
	"hostile>neutral": "Hm. I suppose there's no point arguing. Anyway, what's that over there?",
	"friendly>hostile": "Actually... is this how you treat visitors? Who do you think you are?",
	"friendly>neutral": "Hm? Oh, sorry, I got distracted. What was I saying?",
	"neutral>hostile": "Excuse me? You don't have to be so rude about it!",
	"neutral>friendly": "You're very patient! I like you. Let me know if you need anything.",
}

const OUTCOME_TEXT = {
	"traded": "we traded",
	"declined": "you turned down my offer",
	"parted politely": "you sent me off politely",
	"ignored": "you ignored me",
	"chatted": "we had a long chat",
	"wandered off": "you didn't answer me",
}

const RETURN = {
	"hostile": "You again. Last time, {last}.",
	"friendly": "Hello again! Remember me? Last time, {last}.",
	"neutral": "Oh, it's you! Last time, {last}.",
}

static func pick(rng: RandomNumberGenerator, attitude: String, topic: String, ctx: Dictionary = {}) -> String:
	var arr: Array = LINES[attitude][topic]
	return String(arr[rng.randi() % arr.size()]).format(ctx)

static func swing_line(rng: RandomNumberGenerator, up: bool) -> String:
	var arr: Array = SWING_UP if up else SWING_DOWN
	return arr[rng.randi() % arr.size()]

static func shift_line(from_a: String, to_a: String) -> String:
	return SHIFT.get(from_a + ">" + to_a, "")

static func return_line(attitude: String, last_outcome: String) -> String:
	var last: String = OUTCOME_TEXT.get(last_outcome, "we met")
	return String(RETURN[attitude]).format({"last": last})
