class_name InstructionsTutorial
extends TutorialBook
## General instructions: the story, how to play, ranks and multipliers.


func _build_pages() -> Array[Dictionary]:
	return [
		{
			"title": "One More Night",
			"icon": preload("res://assets/tutorial/tutorial1.png"),
			"text": "Eadgyth is a 400-year-old vampire who has seen it all, and she is bored of living forever.\n\n"
				+ "Over the years, the hunters who came for her left behind a whole collection of weapons. None of them managed to kill her.\n\n"
				+ "Now she wants to try what they couldn't.",
		},
		{
			"title": "How To Play",
			"icon": preload("res://assets/tutorial/tutorial2.png"),
			"text": "Drag items from the shelf into the room.\n"
				+ "Eadgyth is always present and can also move.\n"
				+ "Press play and watch Eadgyth fall into your traps.\n"
				+ "Deal enough damage to reach the room's target and move on.\n\n"
				+ "You can restart each room [b]%d times[/b]. Fail after that and the run is over." % LevelManager.MAX_RESTARTS_PER_LEVEL,
		},
		{
			"title": "Ranks",
			"icon": preload("res://assets/tutorial/tutorial3.png"),
			"text": "Reaching the room's target gives you rank [b]D[/b].\n\n"
				+ "Deal even more damage to climb to [b]C[/b], [b]B[/b], [b]A[/b] and [b]S[/b].\n\n"
				+ "The targets get higher in every room.\n\n"
				+ "The more damage you deal beyond the target, the more [b]blood[/b] you collect to make your items bloodied.",
		},
		{
			"title": "Multipliers",
			"icon": preload("res://assets/tutorial/tutorial4.png"),
			"text": "Each item has a multiplier that boosts the damage it deals. Hits to the head deal extra damage.\n\n"
				+ "The multipliers are shuffled between your items in every room, so the best item keeps changing.\n\n"
				+ "Using the same item more than once [b]lowers[/b] its multiplier.",
		},
		{
			"title": "Swapping Items",
			"text": "After clearing a room, you can swap one of your items for a new one.\n\n"
				+ "Every swap makes [b]all[/b] your multipliers go [b]up[/b] for the rest of the run.\n\n",
		},
		{
			"title": "Bloodied Items",
			"icon": preload("res://assets/tutorial/tutorial5.png"),
			"text": "Every item has a [b]bloodied[/b] version with its own twist.\n\n"
				+ "Any damage you deal beyond a room's target is kept as [b]blood[/b]. "
				+ "Spend it after clearing a room to turn an item on your shelf bloodied.\n\n"
				+ "Changing a bloodied item back to normal is [b]free[/b].",
		},
	]
