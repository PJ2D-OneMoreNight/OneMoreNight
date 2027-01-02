class_name InstructionsTutorial
extends TutorialBook
## General instructions: the story, how to play, ranks and multipliers.
## Told like the interactive tutorials: Eadgyth's thoughts, then what to do in a [method TutorialCoach.hint].


func _ready() -> void:
	page_content.add_theme_font_override("normal_font", preload("res://resources/fonts/eadgyth_voice.tres"))
	page_content.add_theme_font_override("bold_font", preload("res://resources/fonts/eadgyth_voice_bold.tres"))
	super._ready()


func _build_pages() -> Array[Dictionary]:
	return [
		{
			"title": "One More Night",
			"icon": preload("res://assets/tutorial/tutorial1.png"),
			"text": TutorialCoach.hint("You are [b]Eadgyth[/b].") + "\n\n"
				+ "Four hundred years in this house. I've seen it all, and I'm so bored of living forever.\n\n"
				+ "Every hunter who came for me has failed. All they left behind is a fine collection of weapons.\n\n"
				+ "Tonight, I'll do it myself.",
		},
		{
			"title": "How To Play",
			"icon": preload("res://assets/tutorial/tutorial2.png"),
			"text": "It's my house. I'll stand wherever I like, and suffer however I like.\n\n"
				+ TutorialCoach.hint(
					"Drag traps from your shelf into the room. You can drag yourself too.\n"
					+ "Press [b]Start[/b] and fall into your own traps.\n"
					+ "Suffer enough to reach the room's target and move on.\n\n"
					+ "You can restart each room [b]%d times[/b]. Fail after that and your night is over."
					% LevelManager.MAX_RESTARTS_PER_LEVEL
				),
		},
		{
			"title": "Ranks",
			"icon": preload("res://assets/tutorial/tutorial3.png"),
			"text": "Is that enough for one room? Or can I take a little more?\n\n"
				+ TutorialCoach.hint(
					"Reaching the room's target gives you rank [b]D[/b]. "
					+ "Suffer even more to climb to [b]C[/b], [b]B[/b], [b]A[/b] and [b]S[/b].\n\n"
					+ "The targets get higher in every room.\n\n"
					+ "The more you suffer beyond the target, the more [b]blood[/b] you collect to make your traps bloodied."
				),
		},
		{
			"title": "Multipliers",
			"icon": preload("res://assets/tutorial/tutorial4.png"),
			"text": "Some will hurt me more than others.\n\n"
				+ TutorialCoach.hint(
					"Each trap has a multiplier that boosts its damage. Hits to your head deal extra damage.\n\n"
					+ "Every swap shuffles the multipliers between your traps, so the best one keeps changing.\n\n"
					+ "Using the same trap more than once [b]lowers[/b] its multiplier."
				),
		},
		{
			"title": "Swapping Items",
			"text": "Still alive. How disappointing. But look what else the hunters left behind...\n\n"
				+ TutorialCoach.hint(
					"After clearing a room, you swap one of your traps for a new one.\n\n"
					+ "Every swap makes [b]all[/b] your multipliers go [b]up[/b] for the rest of the run."
				),
		},
		{
			"title": "Bloodied Items",
			"icon": preload("res://assets/tutorial/tutorial5.png"),
			"text": "So much of my blood on the floor. It would be a shame to waste it.\n\n"
				+ TutorialCoach.hint(
					"Every trap has a [b]bloodied[/b] version with its own twist.\n\n"
					+ "Any damage you take beyond a room's target is kept as [b]blood[/b]. "
					+ "Spend it after clearing a room to soak a trap on your shelf.\n\n"
					+ "Cleaning a bloodied trap back to normal is [b]free[/b]."
				),
		},
	]
