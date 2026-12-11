# Journey Together Forever

**Level to 60 with your friends. Nobody runs ahead, nobody falls behind.**

A World of Warcraft addon for leveling together: your friends, your party, a duo or a whole group of one faction.
You create a **fellowship**, invite your group in one click, and walk the road to 60 as a book of **chapters**. Each
chapter has a level floor, a level cap and the dungeons you clear as a group. When the chapter is done, the next one
opens for everyone.

Built for **WoW Forever**. Every feature, with pictures, is on the
[wiki](https://github.com/Vaderstrom/JourneyTogetherForever/wiki).

![The Overview: where we stand, Focus now, Since last time and Coming up](.github/screenshots/overview.jpg)

![The Chapter page: the stage track, the dungeons and who has cleared what](.github/screenshots/chapter.jpg)

![Quests: the Together tab, the quests you share by zone with the faces of who has them](.github/screenshots/quests.jpg)

## How it works
- Create a **fellowship** and invite your group, or follow the journey **on your own** until you find one. Joining is
  by invitation only.
- The road to 60 is a book of **chapters**. A chapter's dungeons open when everyone has reached its **floor**; stay at
  or below its **cap** until the chapter is done.
- **No bookkeeping**: levels, clears from boss kills, quests and attunements are picked up as you play.
- When the chapter's dungeons are cleared, the next chapter opens for the whole fellowship.
- Or play at **your own pace**: each Adventurer moves through the chapters alone, and levels hold nobody.

More on the wiki: [how it works](https://github.com/Vaderstrom/JourneyTogetherForever/wiki#how-it-works).

## What it does
### Play together
The Overview tells you what to do now. Every dungeon has a page with its story, its bosses, the run (its quests and
the way there, stop by stop) and who in the fellowship is ready. Quests you share, with everyone's progress,
attunements, Gatherings and raids are in the book too. An Adventurer who falls behind catches up chapter by
chapter, and after a week the others can vote to go on without them.

![The Dungeons page: every dungeon of the journey, chapter by chapter](.github/screenshots/dungeons.jpg)

![The Deadmines' page: the story, the bosses and Who is ready](.github/screenshots/dungeon-page.jpg)

![A dungeon's Quests tab: a quest's card and its place on the map of the zone](.github/screenshots/dungeon-quests.jpg)

![The Adventurers page: who is online, away or offline, and a Friend of the fellowship](.github/screenshots/adventurers.jpg)

![Gatherings](.github/screenshots/gatherings.jpg)

More on the wiki: [Play together](https://github.com/Vaderstrom/JourneyTogetherForever/wiki/Play-together).

### Around the campfire
See who in the fellowship can craft what, build a camp together, and play nine games by the fire. Players near your
campfire who are not in the fellowship can join the games too.

![Our camp: the fire, what each of you can bring, and what nobody can](.github/screenshots/camp.jpg)

![By the fire: your campfire, its bar with Campfire games and the players around it](.github/screenshots/campfire.jpg)

More on the wiki: [Around the campfire](https://github.com/Vaderstrom/JourneyTogetherForever/wiki/Around-the-campfire).

### Challenge modes
Hardcore Fellowship, Shared lives, Lord of the Rings, Race to 60 and ten more, chosen when the fellowship is founded.

![Founding: three banners, every challenge in sight; hover one for its rule](.github/screenshots/challenges.jpg)

More on the wiki: [Challenge modes](https://github.com/Vaderstrom/JourneyTogetherForever/wiki/Challenge-modes).

### Lead the fellowship
Shape your own journey, chapter by chapter. Anyone can propose a change to the rulebook, and the fellowship votes on
it. There is a Guild Master tournament too.

![Step 2: choose how you play together](.github/screenshots/play-style.jpg)

![Journey Admin: the ruler, the chapters with their dungeons, and the chosen chapter](.github/screenshots/journey-editor.jpg)

More on the wiki: [Lead the fellowship](https://github.com/Vaderstrom/JourneyTogetherForever/wiki/Lead-the-fellowship).

### Memories
A Chronicle of every run, Firsts as a cabinet of medals, Moments with who was there, a group photo of the whole
fellowship in 3D, and posts to your Discord.

More on the wiki: [Memories](https://github.com/Vaderstrom/JourneyTogetherForever/wiki/Memories).

### On your screen
Journey Together can be an open leather book of its own, or live inside the game's own map, Social, Professions and
calendar windows. A tracker sits under the quest tracker, and banners mark the big moments.

![A dungeon's quests inside the game's map window](.github/screenshots/game-map.jpg)

More on the wiki: [On your screen](https://github.com/Vaderstrom/JourneyTogetherForever/wiki/On-your-screen).

## Install
Install it with the [CurseForge app](https://www.curseforge.com/wow/addons/journey-together-forever), or download the
zip from the [latest GitHub release](https://github.com/Vaderstrom/JourneyTogetherForever/releases/latest) and unpack
it into `World of Warcraft/_forever_/Interface/AddOns/` (the folder must be called `JourneyTogetherForever`). Restart
the game fully after installing or updating, then type `/jtf` or press Shift+J.

## Help and feedback
Everyone in a fellowship should use the same version: the addon tells you when a newer one is out. Please report
problems as [GitHub issues](https://github.com/Vaderstrom/JourneyTogetherForever/issues), with a screenshot and the
text of any Lua error (`/console scriptErrors 1`). The bug button in the book's header has the addresses to copy and
your version. [CHANGELOG.md](CHANGELOG.md) lists what changed.

## License and credits
MIT License, see [LICENSE](LICENSE). Copyright (c) 2026 Vaderstrom.

- Dungeon and boss data comes from the game's own data tables, via [wago.tools](https://wago.tools).
- Questie, Attune, Spoken and Lore Forever are other people's addons. Journey Together Forever opens
  them when you have them installed.

Journey Together Forever is designed and developed by **Vaderstrom**. Claude, Anthropic's AI assistant, has assisted in
its development.
