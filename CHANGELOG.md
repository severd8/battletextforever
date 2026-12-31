# Changelog

## 1.74.1

- **Russian update.** The new window styles, their names and the reminder to type /reload are now in Russian too. Thanks to neshrow! (GitHub #204)
- **Fixed: the window style list fits longer names.** The box in the header was a fixed width, so a long style name in another language (like "Классическая рамка") could be cut short. It now grows to fit the longest name. In English it looks the same as before.

## 1.74.0

- **New: window styles.** A list in the options window's header, next to X, gives BattleText's windows a new look: Current (the red and gold you know), Hairline gold, Slate, Ivory page, Smoke glass, Pixel tight (takes your class colour) and Classic frame. Only the colours change, plus the titles' font in some styles. Every setting stays exactly where it is, so nothing moves or gets cut off, in any language. Pick one, then type /reload to see it. The game doesn't let addons reload for you, so a popup reminds you.
- **Fixed: Blade Flurry shows by name in dungeons too.** In places where the game hides which mob is which, Blade Flurry's extra hits on the second mob still came through as auto attacks (or didn't show at all with auto attacks turned off). They're named Blade Flurry there now as well. (GitHub #200)
- **Fixed: Flame Lash from Heart of Wyrmthalak is named.** BattleText didn't understand trinkets worded "Melee and Ranged attacks have a chance to deal...", so their hits showed with no name and couldn't be hidden on the Spells tab. Those hits are now named after the trinket's spell (Flame Lash), so a Spells tab rule can catch them. (GitHub #199)

Thanks for the shares and the /btf gear dump!

## 1.73.3

- **Fixed: auto attacks no longer go missing after a Rake or Rip tick.** When one of your bleed ticks landed between your swing and that swing's hit, the tick used up the swing, and the auto attack that followed a moment later wasn't shown. Those auto attacks show again. Thanks for the session and its combat log!

## 1.73.2

- **Fixed: your DoT ticks keep their names after you switch target.** In some dungeons the game hides which mob is which. There, once you moved to a new target, every tick of your Corruption, Bane of Agony or Siphon Life on the mob you'd left showed with no name. They're named again. (GitHub #190)
- **Fixed: more Siphon Life heals named.** A Siphon Life heal on you still had no name when the game sent its tick without the hit on the mob. (GitHub #190)
- **Fixed: Death Coil is named.** Its hit showed as a Wrack tick and its heal on you as Siphon Life. (GitHub #190)

Thanks to everyone who shared their data, and for the combat log!

## 1.73.1

- **Fixed: long labels in other languages no longer run into each other.** In the options window, a label too long for its place (a switch's name, a slider's name, or the name before a list) now wraps onto a second line, and everything under it moves down to make room. If a page then needs more space, the window gets a little taller. In English nothing changes. (GitHub #203)
- **Fixed: a long name in a list stays inside its box.** A sound or font name too long for its list now ends in "..." instead of spilling out.
- **Russian translation updated** by neshrow, now covering everything up to 1.73.0. (GitHub #203)

## 1.73.0

- **New: snap a box to the grid.** Hold Shift as you drop a text area, a crit box or the Stealthed sign, and its middle snaps to the nearest point where the grid lines cross. A plain drop still stays exactly where you let go. (GitHub #202)
- **Changed: smaller grid squares.** The grid you see while moving the text areas now has a line every 20 pixels instead of 40.

## 1.72.0

- **Fixed: Blade Flurry's hits show as Blade Flurry.** The extra hit Blade Flurry lands on a second mob was taken for one of your auto attacks. With auto attacks turned off it didn't show at all, and otherwise it looked like a plain white hit. Now it shows with Blade Flurry's name and icon. (GitHub #200)
- **New: "Auto attack icons" switch** (Outgoing tab). Turn it off to drop the weapon icon from your white hits and their misses, while your spells and abilities keep their icons. (GitHub #198)
- **New: type a box's exact place.** While the text areas are unlocked, click a box to pick it and its X and Y show under it. Type a number and press Enter to put it exactly there. The arrow keys still move it one pixel at a time. (GitHub #202)
- **New: a grid while you move the text areas.** A faint grid covers the screen while the areas are unlocked, with the middle of the screen in gold, so lining boxes up is easy. You can turn it off with "Grid while moving" on the General tab. (GitHub #202)
- **Russian translation updated** by neshrow, now covering everything up to 1.71.3. (GitHub #201)

Thanks to everyone who shared their data!

## 1.71.3

- **Fixed: Bloodrage now shows all of its rage.** You saw the rage it gives at once, but not the rage it keeps giving over the next 10 seconds. Now each of those shows too, as "+1 Rage Bloodrage". You need "Power gains" and "Mana and rage from spells" on (Incoming tab). (GitHub #156, #196)
- **Fixed: another gain no longer shows as a second Bloodrage.** If something else gave you a point at the very moment you used Bloodrage (a block, for example), it showed as Bloodrage too.
- **Fixed: a hunter's pet no longer shows your weapon's icon.** For 6 seconds after you swung in melee, your pet's hits looked like your own auto attacks. Now they show as your pet's. (GitHub #195)
- **Fixed: Windfury Totem and Earthbind Totem no longer name a hit.** A hit that landed just as a shaman dropped one of them was named after the totem, which does no damage. (GitHub #197)

Thanks to everyone who shared their data!

## 1.71.2

- **Fixed: a Troll priest's Shadowguard now shows its name.** When someone hit you, Shadowguard's Shadow damage on them showed as a plain number with no name, or was called a Mind Flay tick while you channeled Mind Flay. Now it shows as "Shadowguard". (GitHub #194)
- **Fixed: Hex of Weakness and Shadowguard no longer steal your damage over time names.** A Shadow Word: Pain or Devouring Plague tick that landed just as you cast one of them was named after that spell, even though neither does damage. The tick keeps its own name now, and a resisted Hex of Weakness still shows.

Thanks to everyone who shared their data!

## 1.71.1

- **Fixed: Victory Rush's heal now gets its name, not a healer's.** When someone else healed you a moment before your Victory Rush (a druid's heal over time in a dungeon), their heal showed as "Victory Rush" and your Victory Rush heal showed with no name. Now only the heal that lands with Victory Rush gets its name. (GitHub #191)

Thanks to everyone who shared their data!

## 1.71.0

- **New: buffs and debuffs during fights.** The game hides your buffs from addons in a fight, so BattleText could only show the ones you cast yourself. Turn on "Buffs during fights" (Notifications tab, off by default) and every buff or debuff shows as it goes on you or comes off, like "+Barkskin", "-Rejuvenation" and "+Rend" (debuffs in red). The game gives BattleText the names to show but not to read, so these lines have no icon and single ones can't be left out.
- **New: mana and rage from spells.** Turn on "Mana and rage from spells" (Incoming tab, off by default, needs Power gains) to see what a spell gives you, like "+29 Mana Thrill of Adventure". It also shows Shifting Power's energy ("+40 Energy Shifting Power") when the game hides your energy bar from addons, which kept that line away before. Combo points aren't shown there, and neither is a gain BattleText can't be sure about.
- Both come from the game's own floating combat text, so BattleText turns that on in the background. If you had it off, or you hide the game's own numbers, it stays out of sight, and it goes back to how it was when you turn both off.
- **Fixed: Siphon Life's heals on you now show its name.** Each Siphon Life tick also heals you, but those heals showed as a plain green number with no name. Now they show as Siphon Life, like your other heals. (GitHub #190)

Thanks to everyone who shared their data!

## 1.70.0

- **New: quest objectives in your notifications.** Turn on "Quest objectives" (Notifications tab, off by default) and BattleText shows a line as an objective moves on, like "Boar slain: 3/8". The game's own yellow text at the top of the screen stays as it is. (GitHub #135)
- **Fixed: more casts taking the names of other hits.** Find Minerals, Power Word: Shield, Life Tap, Shadow Ward, Strength of Earth Totem, Battle Stance, Slice and Dice, Vanish and Veteran Adventurer's Loyal Companion hurt nobody, but a hit or heal landing at the same moment showed with their name. Kidney Shot and Charge did the same (an Instant Poison hit showed as "Kidney Shot"); they now only name their own Dodge, Parry, Miss or Immune. Auto Shot no longer names a heal on your pet. Where another spell was cast at the same moment (Smite beside Power Word: Shield), the hit now gets that spell's name. (GitHub #180-#189)

Thanks to everyone who shared their data!

## 1.69.0

- **New: hide the game's purple XP text.** Turn on "Hide the game's XP text" (General tab, off by default), then close the game and start it again. A /reload isn't enough, and the same goes for turning it off. The game can't hide its XP alone, so all of its own pop-up numbers in the world go with it; BattleText's text stays. This is a new way of doing it: the XP is drawn with an empty font, at its normal size, so it no longer needs the huge text size that crashed the Hardcore PTR. If you set WorldTextScale_v2 to 1000 yourself, put it back to 1. (GitHub #135, #172)
- **Fixed: a wrong tooltip.** "Hide the game's own numbers" still said it hides the game's XP too. It hasn't since 1.66.2.

## 1.68.5

- **Fixed: Faerie Fire tells you when it fails again.** Since 1.66.5, BattleText often hid Faerie Fire's own "Immune", "Miss" and "Resist". They show again, and Faerie Fire still never takes the name of someone else's hit. (GitHub #178)

## 1.68.4

- **New: bandages and Cannibalize are named.** Healing from a bandage now shows as "First Aid" and healing from Cannibalize shows as "Cannibalize". Before, those heals had no name, and when they lined up with Thrill of Adventure they were called "Thrill of Adventure" instead, while the real Thrill of Adventure heals lost their name. (GitHub #175)
- **Fixed: "Overpower!" showing when Overpower wasn't ready.** A dodge doesn't always open Overpower: the game gives you a combo point when it does. BattleText now waits for that point, so a dodge that brings none no longer shows "Overpower!". You still get the alert in any stance, so you have time to switch to Battle Stance. (GitHub #177)
- **Fixed: warrior abilities losing their names.** Some warriors have a hidden effect that goes off together with their attacks. When it did, Heroic Strike, Bloodthirst, Execute, Overpower or Victory Rush showed as a plain number, or not at all. They now keep their names. (GitHub #177)
- **Fixed: more casts taking the names of other hits.** Challenging Shout, Dash and (in German) Demoralizing Shout no longer name a hit that lands at the same moment, and Heroic Strike, Whirlwind and Entangling Roots no longer name someone else's heal. (GitHub #173, #177, #178)

Thanks to everyone who shared their data!

## 1.68.3

- **Fixed: BattleText no longer undoes your own world text size.** Since 1.66.2, BattleText put the game's world text size ("WorldTextScale_v2") back to normal whenever it was set to 1000, even when you set it yourself (with Advanced Interface Options or /console) to hide the game's purple XP. Now it only puts back a size it changed itself in an older version. Note: a size of 1000 crashed the Hardcore PTR on kills, so only use it on live realms. (GitHub #172)

## 1.68.2

- **Fixed: wand shots showing as melee hits.** In a group, when another player's melee hit landed on your mob just before your wand's bolt, it could take your shot's place: it showed as a white hit of yours and your wand's real hit was left out. Your wand's bolt is never physical, so a melee hit can no longer take it. (GitHub #160)
- **Fixed: Flametongue Weapon shown as Searing Totem.** A shaman's Flametongue Weapon adds a Fire hit to every swing. With a slow weapon those hits lined up with Searing Totem's rhythm, so they were named "Searing Totem", even after the totem was gone. They now show as "Flametongue Weapon" (after your cast of it, or once most of your recent swings bring one). (GitHub #162)
- **Fixed: Searing Totem lasting too long.** Every rank of Searing Totem was taken to last 55 seconds. Each rank now lasts its own time (30 seconds at rank 1, up to 55 at rank 6), so nothing is named after it once it's gone. (GitHub #162)
- **Fixed: a few casts that do no damage taking hits' names.** Head Scratcher (a hidden effect some mages have every 3 seconds), opening a chest, Silence, Shield Block, and casting a seal (Light, Wisdom, Righteousness, Fury, Crusader, Justice) no longer name a hit that lands at the same moment. Spells cast together with them (Arcane Blast with Head Scratcher, Revenge with Shield Block) now keep their own names instead of showing as a plain number. (GitHub #160, #164, #166, #169)
- **New tip link.** The Ko-fi link on the addon page now goes to ko-fi.com/severd8.

Thanks to everyone who shared their data!

## 1.68.1

- **Fixed: "Immune" and "Resist" now show for spells with a cast time.** When a spell that travels to its target (Wrath, Frostbolt, Shadow Bolt, Lightning Bolt and the like) hit a mob that was immune to it or resisted it, nothing showed. Instant spells like Insect Swarm already showed "Immune". Now the travelling spell's miss shows too, with its name. This works when you play alone; in a group the game doesn't say whose miss it was, so it still stays hidden there. (GitHub #159)

## 1.68.0

- **New: rage and energy from your spells.** With "Power gains" on (Incoming tab), the rage or energy a spell gives you now shows with its name, like "+10 Rage Bloodrage". The game doesn't tell addons about power gains, so BattleText reads your rage and energy bar and gives a rise right after Bloodrage, Charge, Thistle Tea or Shifting Power to that spell. (GitHub #156)
- **New: "All rage and energy gains" switch** (Incoming tab, beside Damage schools). Turn it on to see every rise of your rage and energy, also from hits and energy ticking back, with no name. Off by default.
- If the game hides your bar from addons, nothing shows. Mana gains are unchanged.

Thanks for the report!

## 1.67.0

- **New: choose how numbers move over enemy nameplates.** With "Your hits" or "Your misses" set to Enemy nameplates, the Layout tab now has a Movement list under Enemy nameplates: Scroll (the usual rising column), Pop, Fountain (thrown up and falling to the side) or Horizontal (sliding sideways). It used to be Scroll only. (GitHub #153)
- **New: Russian translation.** The whole options window, chat messages and on-screen words are now in Russian on a Russian game, thanks to neshrow. (GitHub #154)
- **Layout tab: long names no longer run under the lists.** The lists now start after the longest name, so longer words in other languages fit.

Thanks for the idea and the translation!

## 1.66.6

- **Fire mages: Ignite is named, and Pyroblast and Fireball no longer lose their names.** Ignite's burn showed as plain Fire numbers with no name. Worse, BattleText took those hits for an unknown damage over time, so a Pyroblast or Fireball landing at the same moment was shown as a bare number, and that Pyroblast's ticks after it had no name either. A Fire crit from one of your spells now starts Ignite, and its hits 2 and 4 seconds later are shown as "Ignite". (GitHub #152)
- **Mages: Arcane Missiles no longer names other players' hits.** In a group, another player's Frost crit that landed just as you started Arcane Missiles showed as "Arcane Missiles". Channeled and area spells (Arcane Missiles, Mind Flay, Blizzard, Searing Totem and the like) now only name hits of their own school as you cast them. (GitHub #152)

Thanks for sharing your data and the report!

## 1.66.5

- **Druids: Faerie Fire, Feral Charge (Cat) and weapon stuns no longer name other hits.** A Shadow or white hit that landed as you cast Faerie Fire showed as "Faerie Fire", a party member's heal as "Feral Charge (Cat)", and a hit on another mob as "Stun". None of these spells do damage, so they now never name a hit. (GitHub #148)
- **Warriors: Rend ticks during Reckless Swings are named Rend again.** A Rend tick that landed as you used Reckless Swings showed as "Reckless Swings". (GitHub #150, #151)
- **Undead: Touch of the Grave only names Shadow hits.** In raids, a Holy or Nature hit that landed while someone healed you could show as Touch of the Grave, and the heal with it too. Touch of the Grave always does Shadow damage, so other hits are left alone now. (GitHub #144)

Thanks to everyone who shared their data!

## 1.66.4

- **Casters: other players' melee hits no longer show as yours.** Priests, mages, balance druids and other casters saw random white melee hits in their numbers, mostly from the tank on their target. A combat log line of yours that nothing used (a tick's, an area spell's, Thrill of Adventure's) could be grabbed by any white hit up to a second later. Only a swing's line comes that far ahead of its hit, so now only your own swings (and your pet's blows) can take it. In the shared data this stops 24 such hits for a balance druid, 33 for a shadow priest and 19 for a mage. Thanks for the report and the shared data! (GitHub #140, #142, #129, #130)
- **Mages: Arcane Missiles is never named on a heal.** A raid member's heal on your party that landed as you cast it showed as "Arcane Missiles". (GitHub #139)
- **Hunters: First Aid and Immolation Trap no longer lend their name to your pet's hits.** Your pet's white hit landing as you bandaged or set a trap showed as "First Aid" or "Immolation Trap". (GitHub #141)

## 1.66.3

- **Shamans: your Lightning Bolts in groups show again, and other players' hits no longer show as yours.** A bolt's combat log line arrives a moment before its damage (up to about a third of a second). BattleText only looked a split second back, so many bolts were dropped. Worse, a party member's Shadow, Holy, Arcane or white hit landing in that moment grabbed the bolt's line and showed as your damage. While a spell of yours is on its way to a mob, that line is now kept for it. In the shared data this names 21 more of your bolts and stops 25 other players' hits showing as yours. Mages and others with spells that fly (Frostfire Bolt, Ice Lance, Arcane Wrath, Hammer of Wrath) also get a few more of their hits named. Found in shared data, thank you! (GitHub #128)

## 1.66.2

- **Fixed a game crash on the Hardcore PTR when killing a mob.** With "Hide the game's own numbers" and Experience both on, BattleText hid the game's own "+XP" text by drawing it far too big to see. The PTR crashes when it tries to draw text that big. BattleText no longer does this, and if it left your world text at that size, it goes back to how it was. Thanks for the report and the error screenshot! (GitHub #135)
- **BattleText's own "+XP" is now off by default.** Since the game's own +XP text shows again, every gain would show twice, so BattleText's Experience notification is switched off (once, for everyone). If you'd rather have it in BattleText's area, turn it back on under Notifications > Experience.

## 1.66.1

- **Bloodspiller's Rend now shows every tick.** The bleed from the Bloodspiller axe ticks every second, but BattleText timed it like a warrior's Rend (every 3 seconds). Only every third tick was named Rend, and the rest showed as plain white hits. All ten ticks are now named Rend. Found in shared data, thank you! (GitHub #137)

## 1.66.0

- **Shadow priests: Vampiric Embrace's heals now show.** The health your Shadow damage gives your party and you through Vampiric Embrace mostly showed with no name, or not at all, and once in a while as "Mind Flay". They're now named Vampiric Embrace. As a bonus, other players' hits that used to grab those heals' place no longer show as yours. Found in shared data, thank you! (GitHub #129)
- **Retribution Aura from a party paladin is no longer shown as your damage.** When a paladin's aura was on you, its hits back at the mob showed as your own "Retribution Aura" damage. That damage is the paladin's, so it now only shows for paladins. (GitHub #131)
- **More spells no longer lend their name to hits they didn't do.** Warriors: Rend ticks showed as Battle Shout, Berserker Stance, Bloodrage or Disarm, and Shield Block took a Holy hit. Paladins: Summon Charger and Cleanse were named on party heals. Mages: Presence of Mind took a Shadow hit, and Food a heal. These now name nothing, so Rend's ticks show as Rend again. (GitHub #130, #132, #133)
- **Shamans: Lightning Bolt and Chain Lightning are never named on a heal.** A party member's heal that landed as your bolt went off showed as "Lightning Bolt". (GitHub #128)

## 1.65.9

- **Druids: heals cast on a party member under your mouse now show.** On WoW Forever players have a surname, and BattleText didn't recognise the full name the game gives for who a spell went to. With one friend targeted and your Rejuvenation or Regrowth cast on another (a mouseover heal), BattleText thought it went on your target, so the real ticks and their Bloom never showed. Casts on yourself had the same problem. They now go to the right person.
- **Druids: Bloom is named again at higher ranks.** Higher ranks of Rejuvenation (15 seconds) and Regrowth (27 seconds) last longer than the low ranks, and their Bloom showed with no name. It's now named at every rank seen so far.
- **Corpse Eater now shows its own name, and no longer hides the name of the attack it came with.** When Corpse Eater went off with Revenge, Cleave or Victory Rush, that attack showed as a plain white hit, and Corpse Eater's Shadow damage often showed with no name. Its heal on you showed with no name, or as "Thrill of Adventure" out in the world. Each one now gets the right name. Found in shared data, thank you! (GitHub #124)

## 1.65.8

- **Warriors: Victory Rush's heal now shows as Victory Rush.** The health Victory Rush gives you showed as "Thrill of Adventure" out in the world, and with no name in dungeons. It's now named Victory Rush, with its icon. Found in shared data, thank you! (GitHub #119)
- **Mages: Ice Lance no longer gets mixed up with Frostfire Bolt.** When you cast Ice Lance right as a Frostfire Bolt finished, the Ice Lance hit showed as "Frostfire Bolt" and the bolt's own hit had no name. Each hit now gets its own spell. (GitHub #120)

## 1.65.7

- **A few more spells no longer lend their name to hits they didn't do.** Priests: a Devouring Plague tick showed as "Dispel Magic". Hunters: your pet's hits showed as "Bestial Wrath", "Rapid Fire" or "Intimidation" when they landed as you used them. These spells only buff you or command your pet, so they now name nothing. Found in shared data, thank you! (GitHub #109, #114)
- **German translation complete again.** All the newer lines (sharing data, Windfury, hit notes, dispels) are now in German, and the loot quality names match the game's own ("Selten", "Rar"). Thanks to ogogo1! (GitHub #111)

## 1.65.6

- **Druids: Frenzied Regeneration's heals now show its name.** In bear form, the heal you get every second from Frenzied Regeneration showed as a plain heal with no name. Each one is now named Frenzied Regeneration, with its icon.

## 1.65.5

- **Druids: Shifting Power no longer names a hit.** Shifting Power only gives you energy, but a Rake tick that landed as you used it showed as "Shifting Power". It now names nothing, so the tick keeps its own name.

## 1.65.4

- **More hits no longer take the name of a spell that couldn't have done them.** A few more spells were lending their name to whatever landed at the same moment. Warriors: a white hit showed as "Taunt", and another player's group heal on your party as "Sunder Armor". Priests: a Shadow Word: Pain tick showed as "Greater Heal". Hunters: a dodge showed as "Hunter's Mark" and a hit as "Aspect of the Hawk". Taunt, Hunter's Mark and the Aspects now name no hit, the priest's direct heals only name heals, and Sunder Armor never names a heal. Found in shared data, thank you! (GitHub #103-#107)

## 1.65.3

- **Warriors: Rend's ticks no longer show as "Demoralizing Shout".** A Rend tick landing just as you shouted took the shout's name. Demoralizing Shout does no damage, so it now names nothing, like Demoralizing Roar since 1.65.2. Found in shared data, thanks! (GitHub #102)

## 1.65.2

- **Fewer hits named after the wrong spell.** When you used a spell that does no damage, like Prowl, Stealth, a druid form or Demoralizing Roar, any hit that landed at the same moment could take its name. A killing swing showed as "Prowl", Thorns as "Demoralizing Roar", and someone else's heal on your party as "Dire Bear Form". A Healing Potion could name another player's Fire hit too. These spells no longer name any hit, and a potion only names its own heal on you. Found in the data players sent with `/btf share`: thank you! (GitHub #95-#101)

## 1.65.1

- **`/btf share` now gives you the form's address to copy.** The game can't open web pages, and chat can't be clicked or copied from, so the GitHub link in chat was no help. `/btf share` now opens in two steps: first the Share data form's address, selected so you can press Ctrl+C and paste it into your browser. Click **OK**, and your packed data comes up to copy into the form.

## 1.65.0

- **New: `/btf share`, to help make spell names right for your class.** BattleText now quietly keeps your last 20,000 combat lines (as `/btf debug` did, saved through reloads and logouts). After playing a while, type `/btf share`: it packs them into one string to copy. Paste it in a **Share data** issue on GitHub (the link is in chat). Real play from classes and specs the author doesn't play is what fixes wrong or missing names fastest. If you also typed `/combatlog`, the form says how to add the game's own log file. The lines only hold the names of mobs and players near you, never anything about your account.
- **`/btf debug` is now the off switch.** Recording is on to start with, also for existing players. Type `/btf debug` to stop it (and clear the saved lines), and again to turn it back on.
- **A gentle reminder.** At most once a week, after a fight and only once you've played enough to have something to share, a line in chat asks if you'd send your lines. Turn it off on the General tab: **Ask me to share data**.

## 1.64.1

- **Mithril and Thorium Shield Spikes are named.** When you block, the spike on your shield hits back. Only the Iron Shield Spike was known, so a Mithril or Thorium spike's hit showed as a plain white hit with your weapon's icon. It now shows as "Mithril Shield Spike" or "Thorium Shield Spike", like your other damage shields (GitHub #85).
- **"Killing blow!" and the kill sound now come when an auto attack kills.** The game sends a white hit's damage a moment after the swing, and by then the mob is dead and its nameplate gone, so the killing swing never reached BattleText: no notice, no sound. A swing of yours at your target right before it dies now counts as the kill. (The killing swing's number still can't be shown: the game never sends it to addons.) Thrill of Adventure's first heal after such a kill is named too. (GitHub #94)

## 1.64.0

- **`/btf debug` now stays on and saves its log.** It no longer turns itself off when you log in or reload. While it's on, the last 20,000 lines are saved with your settings each time you /reload or log out, so a whole play session can be sent from the saved file without `/btf copy`. A chat line at login reminds you it's still on. Type `/btf debug` again to stop it (that also clears the saved log).
- **Thrill of Adventure heals are named more often.** Its first heal now also counts from the kill itself, not only from your last hit. That last hit can be 3 seconds back when the killing blow was a Thorns hit or a party member's. If the first heal still goes unnamed, two of its heals 2 seconds apart with exactly the same text are enough, and the rest of the chain follows.
- **Druids: Regrowth on yourself with a friend targeted is named.** If you cast Regrowth on yourself while a friend was your target, its heal could show with no name, because it was taken to be on the friend. When its heal lands on you in the same moment, with nothing on the friend, it's now named.
- **Heals on you get the right name more often.** If your Combat Log's "My actions" lines are coloured by kind (BattleText sets this up for you), BattleText now tells a one-off heal from a heal over time by its line. Thrill of Adventure heals no longer take the name of your Regrowth, Rejuvenation or Thorns, and a Regrowth you cast on yourself right before a Rejuvenation keeps its name.
- **Groups: the tank's hits aren't shown as yours when your swing misses.** When your auto attack was dodged or parried, the tank's Shield Slam, Thunder Clap or white hit landing just after could show as your hit, and your own miss was dropped. A swing of yours that lands always comes with its own line, so a swing without one now only counts for a miss.
- **Healers: a cast that fails no longer loses where your heal was going.** If you started Regrowth on a friend and then tried another spell that was refused, the Regrowth could be dropped when it landed. It now shows on the friend it went to.

## 1.63.4

- **Healers: Regrowth's tick isn't named Rejuvenation any more.** If Regrowth ticked on a friend just after you cast Rejuvenation on them, that tick showed as "Rejuvenation". Rejuvenation doesn't heal when you cast it, only when it ticks, so the tick now keeps Regrowth's name.
- **Druids: Wild Growth and Regrowth ticks on the same friend no longer swap names.** When both ticked on someone a split second apart, each could show the other's name, and Regrowth's last tick could lose its Bloom. Each heal now gets the name whose beat it's on, and the Bloom shows.

## 1.63.3

- **Iron Shield Spike and Aegis of the Scarlet Commander are named.** When you block, an Iron Shield Spike and the Aegis's Scarlet Retribution hit back. The Aegis's hit was named after your seal, and the spike's showed as a plain white hit. They now show as "Iron Shield Spike" and "Scarlet Retribution", like your other damage shields (GitHub #92).

## 1.63.2

- **Undead: Touch of the Grave is named when it lands right before a Thrill of Adventure heal.** If the racial went off about 1.7 seconds after a Thrill heal, its heal was taken for Thrill's, its Shadow hit showed with no name, and Thrill's real heal a moment later had no name either. Now each one gets its own name.
- **Wand misses show.** A missed wand shot was dropped instead of showing as a miss. When you're not in a group, it now shows like any other miss.

## 1.63.1

- **Mages: Ice Lance is named.** Ice Lance hits showed as a plain number with no name or icon, because BattleText didn't know the spell yet. They now show as "Ice Lance" with its icon (GitHub #90).

## 1.63.0

- **New "Show Windfury hits separately" switch on the Motion tab.** Since 1.60.0, Windfury and other extra attacks add up with the white hit that gave them, like "123 (x3)". That keeps the screen tidy, but you can't see each hit's own number. Turn this switch on to see every extra hit on a line of its own again. It's off by default, so nothing changes unless you turn it on (GitHub #89).

## 1.62.1

- **Paladins: Seal of Light heals are named.** The heal from Seal of Light (and from Judgement of Light on the mob you're hitting) showed as Thrill of Adventure or with no name. It lands with your swing or your melee strike, so it now shows as "Seal of Light", or "Judgement of Light" once the seal itself has run out (GitHub #88).

## 1.62.0

- **Rogues: Death Mark is named.** Its stored damage lands once, 6 seconds after you use it, as a physical hit. Nothing told BattleText that hit was coming, so it showed as a plain white hit with your weapon's icon. Now it shows as "Death Mark" (GitHub #80).
- **Warriors: "Victory Rush!" alert.** When a kill opens Victory Rush, it now shows with your other ability alerts, even though the mob you killed is dead or you have no target left. Turn it off with Ability alerts on the Notifications tab, or hide just this one on the Spells tab (GitHub #83).
- **New "Show hit notes" switch on the Outgoing tab.** Turn it off to drop the grey "(glancing)", "(blocked)", "(absorbed)" and "(resisted)" after your own hits. Hits on you keep theirs (GitHub #82).

## 1.61.2

- **Hunters: your pet's blows no longer take Auto Shot's name.** When your pet hit the mob while an Auto Shot was on its way, the pet's blow was named Auto Shot, and the real shot landed right after with no name. Each Auto Shot's combat log line comes in its own colour (since 1.61.0), so now only the hit that comes with that line is named Auto Shot. This needs the coloured "My actions" lines, which BattleText sets up for you after one `/reload`.
- **Bloom heals are named.** Resto druids with Bloom get an extra heal when Rejuvenation or Regrowth runs out. It showed as a heal with no name; now it shows as "Bloom", on your group and on you.

## 1.61.1

- **Thrill of Adventure heals are named again when your heals over time tick.** When one of its heals landed in the same moment as a Rejuvenation or Regrowth tick on you, both heals took the HoT's name, and Thrill's remaining heals then showed with no name. A heal over time now names one heal per tick.
- **Thorns hits that land ahead of the blow are named.** Thorns hits back before the mob's blow shows up on you. When a blow had just been answered, the next Thorns hit showed with no name. Now it waits for the blow that follows.

## 1.61.0

- **Lacerate ticks are named.** A bear's Lacerate ticks showed as plain numbers. They now show as "Lacerate", also when you stack it again (the ticks keep their beat when you recast it).
- **White hits that land late show again.** An auto attack's hit can land up to 1.5 seconds after your swing. BattleText waited only 1.2 seconds, so some of your white hits were dropped. Now they show.
- **In a group, a tick no longer takes your swing's line.** When a dot of yours ticked right after a swing, it could use up the swing's combat log line, and your white hit was then dropped.
- **The Combat Log's "My actions" lines are now coloured by what they are**: spell hits gold, ticks purple, white hits light grey, heals green, misses in paler shades. This is written when you log out or `/reload`, so it shows after one `/reload`. Other filters aren't touched. It lets BattleText tell later which kind of hit each line was.
- For bug reports: `/btf debug` now writes each line's colour and what kind of hit it means.

## 1.60.0

- **Windfury hits add up.** With "Add up rapid hits" on, the extra hits from Windfury Weapon now add onto the white hit that gave them, so a swing and its two Windfury hits show as one number like "245 (x3)" instead of three numbers flooding the screen. After a Stormstrike, the Windfury hits share a line of their own. Your other white hits still show one by one, and crits still get their own big line. This works for other extra attacks too, like Hand of Justice and Sword Specialization. Thanks to omegadonut-beep for the idea (GitHub #79).

## 1.59.3

- **German translation updated** (thanks ogogo1). Everything added since 1.42.0 is now in German: the Crits and Sounds tabs, the Your pet card, the Stealthed sign and its style window, the icon picker, loot quality, the Combat Log check, `/btf mark` and `/btf verify`, and the miss words. Only the new Dispels tooltip from 1.59.2 is still in English.

## 1.59.2

- **Bash counts as an interrupt.** A druid's Bash stops an enemy's cast with its stun, so "Interrupted <spell>" now shows when your Bash stops your target's cast, like Kick or Pummel.
- **Dispels: the tooltip now says what BattleText can really show.** On WoW Forever the game hides from addons what a cure or dispel took off, so BattleText shows the spell you cast ("Cure Poison", "Cleanse"). The old tooltip promised "Dispelled Deadly Poison" and said to tick a Combat Log box. That box can't change this, so you don't need it for BattleText.
- For bug reports: `/btf debug` now records every enemy cast that gets stopped and who the game says stopped it, and `/btf report` lists them.

## 1.59.1

- **Other players' spells no longer show as your white hits in a group.** When a party member's spell (a mage's Frostbolt, a warlock's Shadow hit) landed on your mob at the very moment you swung or used an ability, BattleText could take it for your auto attack and show its number. Now the combat log line that comes with your swing or your ability counts only for that swing or ability, never for someone else's spell.
- Your auto attack's blow that kills the mob can show again in that case: the other player's spell had been using up its line.
- **Healers: party members' hits no longer show as yours.** Your heal-over-time ticks each send a combat log line, and when BattleText didn't use that line up, the next hit on your target (anyone's) could take it and show as your white hit or spell. Fixed for:
  - **Wild Growth** (druid rune): now known, so its ticks on your group show as "Wild Growth", including the ones on you.
  - **Your heals over time ticking on you** (Rejuvenation, Regrowth, Wild Growth): their line now counts for that heal only.
- **A mob no longer shows twice in dungeons.** When your target targets itself (a mob healing itself), every hit on it showed a second time ("281 281"). In dungeons the game hides who your target's target is, and BattleText took it for another mob.

## 1.59.0

- **Hide your pet's name from its hits.** New "Show pet name" switch in the new Your pet card on the Colors tab. Turn it off and your pet's hits show as just the number, without "(Fluffy)" in front, and a hunter's hawks without "(Hawk)". On by default, so nothing changes unless you turn it off. The fight summary still lists your pet's hits under its name.
- **Your pet's hits in a color of their own.** New "Pet in its own color" switch with its color square, beside it. Your pet's and hawks' hits and misses then show in that color, so you can tell them apart from yours at a glance, with or without the name. Off by default. A color you gave a spell on the Spells tab still wins. Thanks to vitamanic for the idea (GitHub #76).

## 1.58.0

- **New Crits tab: every crit setting in one place.** Crit font, crit outline, crit size, smallest crit, where crits show (stay in place, their own box, above their area) and the crit colors were spread over the Text, Motion and Colors tabs. They're all on the Crits tab now.
- **New Sounds tab: every sound in one place.** The sound volume (was on General), the crit and kill sounds (were on Notifications) and the low health and low mana sounds (were on Incoming) are all on the Sounds tab, each with its switch and its pick of sound. The low health and low mana switches are still on the Incoming tab too, beside the low mana line.
- Your settings are unchanged; only where you find them moved. Reset colors on the Colors tab now sits under the colors and still resets the crit colors too.

## 1.57.1

- **Healers: friendly player names stay hidden once you hide them.** BattleText turns on the names over friendly players once, so your heals on players outside your group can show. If you hid them again (Shift-V or the game's options), turning BattleText or "Heals you do" off and on again turned them back on. Now it only turns them on once. To get them back from BattleText, turn "Names over friendly players" off and on again on the Healing tab.
- **Turning "Names over friendly players" off no longer undoes your own nameplate changes.** It puts back only the nameplate settings that are still as BattleText left them. If you changed one since, yours stays.
- **A damaged settings file no longer breaks BattleText.** Settings are now checked as they load. One that isn't the right kind (for example after the file was edited by hand or cut short) goes back to its usual value, and a number out of range is brought into it. Before, a broken color setting could stop BattleText from loading at all.
- Behind the scenes: notes in the code cleaned up, and the tests now treat hidden game values the way the game does.

## 1.57.0

- **Warriors: "Overpower!" now shows when Bloodthrill opens it** (GitHub #73). The Fury talent Bloodthrill (the one tied to Rend) can make Overpower usable without your target dodging. BattleText only watched for dodges, so those procs never showed. On WoW Forever, Overpower is opened by giving you a hidden combo point, both after a dodge and from Bloodthrill, so BattleText now shows "Overpower!" whenever a warrior gets that point. A dodge still shows it once, not twice. Warriors no longer see a "1 CP" line for it either.
## 1.56.1

- **Hunters: your hawk's hits show again** (GitHub #72). With your Combat Log on "My actions", only Summon Hawk's first dive showed, and every hit the hawk made after that went missing. The game sends no combat line for your hawk (on "My actions" it only sends lines for what you do yourself), and BattleText was treating every hit without a line as someone else's. Now, when you're not in a group, a physical hit with no line on a mob your hawk is attacking shows as "(Hawk)". If your pet is on the same mob, those hits still show with your pet's name, because the game doesn't say which of the two hit. In a group they still can't be told from other players' hits, so they aren't shown there.

## 1.56.0

- **New: a one-click fix when your Combat Log isn't on "My actions".** BattleText names your hits by the game's own combat line for each of them, and the game only sends those lines for your attacks when the Combat Log tab is set to **My actions**. On another filter, like "What happened to me?", BattleText has to guess which spell hit by timing, and that's where most wrong names came from. Now, when your Combat Log is on another filter, a line in chat says so and a **Set Combat Log to My actions** button shows at the top of your screen. One click opens the Combat Log tab, picks My actions and switches back to your tab. The game remembers the choice, so it's a one-time click. Right-click the button if you want to keep your filter; it won't ask again until you're on a different one.

## 1.55.2

- **Rip's ticks no longer swap with your white hits.** BattleText used to name a hit as a Rip tick just because it landed near Rip's 2-second beat, since Rip's ticks were thought to come with no combat line. They do come with one when the Combat Log is set to "My actions". So a white crit landing a quarter second early was named Rip, and the real Rip tick right after it showed as a white hit. Now Rip works like Rake: once its ticks are seen with their lines, its beat alone no longer names anything for the rest of that fight, and before that only a hit right on the beat counts.
- **Tip: set your Combat Log to "My actions".** Click the Combat Log tab in your chat window and pick **My actions** at the top. With "What happened to me?" selected, the game sends BattleText no lines for your own attacks, so it has to guess more, especially in a group.

## 1.55.1

- **Backstab and Touch of the Grave are named right when they land together.** Opening with Backstab as an Undead rogue, Touch of the Grave often goes off in the same moment. BattleText named the Shadow damage "Backstab", showed Backstab's real hit as a plain white hit, and showed Touch of the Grave's heal on you with no name. Now Backstab gets its own hit, and the Shadow hit and its heal are both named Touch of the Grave. Found with the new `/btf verify` window, which showed the game's own line for that heal.

## 1.55.0

- **New: `/btf verify` to check BattleText's spell names in game.** It opens a small window. Each combat line the game keeps hidden from addons shows there, drawn by the game itself, so it reads with the real spell's name. Next to it is what BattleText named in that same moment. If they disagree, a screenshot of the window shows exactly which hit was named wrong, which makes bug reports much quicker to fix. Each line also gets a number and a count of how often that number has come. Type `/btf verify` again (or close the window) to stop. The window has Pause and Clear buttons and can be dragged by its top bar.
- **Rake's ticks can't be switched off for a whole session any more.** BattleText counts whether your game sends a combat line with each Rake tick. A wrong count once stopped Rake's ticks being named until you logged out. The count now starts fresh with every fight.
- Behind the scenes: every hit in all of BattleText's recorded real fights is now checked on every change. A fix can no longer quietly change how other hits are named.

## 1.54.0

- **New: `/btf mark` to point at what went wrong.** With `/btf debug` on, type `/btf mark` and a few words (for example `/btf mark Rake shown white`) right after something looks wrong. The note goes into the recorded lines at that moment, and `/btf report` lists each mark first with the lines from the few seconds before it. That makes a bug report much quicker to read, because there's no hunting through thousands of lines.
- **`/btf report` finds unnamed spell hits again.** Since the debug times went to three decimals (1.47.2), the report's check for "a cast of yours whose hit showed with no name" quietly found nothing. It reads the new times properly now.
- **Reset all and "Settings for this character only" wait until the fight is over.** During a fight the game won't let BattleText change the names over friendly players back, but Reset all still wiped BattleText's note of how you had them. So friendly names could stay on for good. Both now say "can't change that during a fight" and change nothing until you try again after it. (GitHub #62.)

## 1.53.3

- **Riptide's healing now shows.** BattleText didn't know Riptide heals over time, so its ticks on a friend were taken for someone else's heal and never showed in your Healing area, and on yourself they came with no name. Riptide is now known like Renew and Rejuvenation: each tick shows with its name, every 3 seconds while it lasts. (GitHub #59, thanks to hivshinobi-netizen.)

## 1.53.2

- **Cursed Murloc Eye's 2 damage is hidden again for Undead players.** With "Hide hits below" set, the Eye's extra 2 Shadow damage still showed now and then for Undead characters. BattleText thought any Shadow hit might be Touch of the Grave, so when two Eye hits landed together, or one came just before or after a spell, it couldn't tell and showed them. Touch of the Grave always heals you in the same moment it hits, so now a Shadow hit with no heal on you is never taken for it, and the Eye's hits are hidden as they should be.
- **Touch of the Grave no longer grabs other heals.** BattleText waited a moment after a Shadow hit for a heal on you, and any heal in that time counted. Thrill of Adventure's heals often landed then, so the Eye's 2 showed as "Touch of the Grave 2" and the Thrill heal showed as Touch of the Grave. Now only a heal in the very same moment as the hit counts, and Thrill of Adventure's heals never do. Shadow hits also show a little sooner, since nothing waits for a heal any more. (GitHub #58, thanks to OdysseaLUL.)

## 1.53.1

- **The Start BattleText button no longer keeps coming back, and other people's hits stop showing as yours.** BattleText watches for the game's combat lines stopping mid-fight. It took a stretch of your attacks with no line as proof that they had stopped. But some classes, druids especially, get no line for most of their own attacks, and the count also carried over from one fight to the next. So BattleText wrongly decided the lines were gone: in a group it showed everyone's hits as yours, and the Start button popped up again after the fight. Now it asks the game whether the lines are on, and only acts if they really are off and can't be turned back on. (GitHub #57, thanks to Farsenur, and #60, thanks to onibaku789.)

## 1.53.0

- **The "Stealthed" sign can go anywhere, in its own look.** Turn on "Move the text areas" (General tab) and the sign shows in a **Stealthed** box, even out of stealth. Drag it anywhere, for example over your unit frame, or click it and nudge it with the arrow keys. Reset positions puts it back above the notifications. The new **Style** button beside Stealthed on the Notifications tab opens a small window with its **font**, **size**, **color** and a **Class color** switch, so it can be small and in your class's color. (GitHub #51, thanks to nedempst.)
- **Crit size no longer changes the Stealthed sign.** The sign used the crit size, so moving the Crit size slider resized it while it showed. It has its own size now, starting at the size it had before.
- **Crits can sit above their area.** New on the Motion tab, in the Crits card: **Crits above their area**. Crits that stay in place then hold just above the area, clear of the lines scrolling through it, instead of halfway down beside them. It's on for new installs. If you already use BattleText, your crits stay where they were until you turn it on.

## 1.52.0

- **Crits can go anywhere.** New on the Motion tab, in the new **Crits** card: turn on **Crits in their own box**. Then turn on "Move the text areas" (General tab) and each area shows a small crit box ("Outgoing crits", "Incoming crits"...). Drag it wherever you want that area's crits to hold, even onto your unit frame, or click it and nudge it with the arrow keys (Shift moves 10). Moving an area takes its crit box along, and Reset positions puts them back. It's off by default, so nothing moves until you turn it on. (GitHub #51, thanks to nedempst.)
- **Crit size goes from 50% to 400%.** The **Crit size** slider (now on the Motion tab, in the Crits card) can make crits smaller than your other lines, or much bigger than before. "Smallest crit" moved up beside Text size on the Text tab.
- **Crit colors for heals and crits on you.** The Colors tab has a new **Crit colors** card. Each row is a switch with its color right next to it: **Your crits** (the one from 1.50.0), **Crit heals** (yours and the ones you get) and **Crits on you** (crushing blows too). Click a color box to pick its color. All three are off by default. "Show sample text" now follows these switches too.

## 1.51.1

- **The kill sound and "Killing blow!" work again when you play alone.** They went by the game's "You killed" combat line, and the game doesn't send it to addons, so they never came. Now BattleText sees the kill itself: a mob you've been hitting that dies right after a hit. This needs enemy nameplates on, or the mob as your target. In a group the game doesn't say whose hit landed the kill, so there it still only works when the game shows that line.
- **Rake's last ticks show.** When a mob ran from you with Rake on it, a tick could go missing ("no line of yours with it" in /btf debug) if nothing else had happened for a while. Alone, a bleed's tick on its beat now always shows.

## 1.51.0

- **Every sound is loud enough now, with a Sound volume slider.** The game plays some of its own sounds very quietly: Whoosh at 1% (so it seemed to play nothing at all), Power up at 2.5%, Impact at 25% and Crafting crit, the default crit sound, at 40%. BattleText now plays every sound at the same volume, set with the new **Sound volume** slider on the General tab (100% to start with). Your game's Master volume still applies on top. (GitHub #51, thanks to nedempst.)
- **"Stealthed" sign.** New on the Notifications tab: turn on **Stealthed** and a steady "Stealthed" shows just above the notifications while you're in Stealth, Prowl or Shadowmeld, and goes as soon as you come out. It's off by default. (GitHub #51, thanks to nedempst.)

## 1.50.0

- **Crits can have a color of their own.** New on the Colors tab: turn on **Crits in their own color** and pick the color beside it. Your melee, ability and spell crits then all show in that color instead of white, gold or their school's color, so they stand out even more. It's off by default, so nothing changes until you turn it on. Your pet's crits and your heals keep their usual colors, and so do crits below "Smallest crit" (Text tab). (GitHub #56, thanks to laynetz-prog.)

## Older versions

The changes before 1.50.0 are in [CHANGELOG-OLDER.md](https://github.com/severd8/battletextforever/blob/main/CHANGELOG-OLDER.md).
