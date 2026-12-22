# Swarm Garden

A Roblox garden farming simulator: grow crops, chase rare mutations, and defend your garden from bug monster swarms every weekend.

Design doc: https://claude.ai/artifact/H6T2ur14D6doNZpkpEJ4Dt

## What works now (milestone 1: playable farm)

- 6 garden plots per server, 12 soil tiles each, built from code
- Seed Shop with 11 seeds in 6 rarities; stock rotates every 5 minutes, rare seeds show up rarely
- Plant from your seed hotbar, plants grow in real time (offline too)
- Harvest rolls a size and stacking mutations (Big, Shocked, Golden, Rainbow; Crystal on Swarm Weekends)
- Server-wide shout when someone grows a Golden or Rainbow crop
- Market: sell your whole backpack for Coins
- Collection book tracking (data only; UI comes in milestone 2)
- Saving with DataStores, autosave every 60 s, safe against failed loads

## Pets and Powers

- 46 pets across 8 eggs (Garden, Farm, Forest, Bug Hunter, Jungle, Arctic, Mythic, and the Swarm Weekend Queen's Egg)
- One pet is out at a time; equipping another swaps it in.
- Each pet has a role: Grow (faster plants), Luck (better mutations) or Guard (fights swarm bugs). Rarity sets its strength.
- Any hatch has a 1 in 50 chance to be Shiny (double power)
- 15 collectible Powers (Laser Eyes, Freeze Beam, Fire Breath, Lightning Zap, Black Hole...) from 3 Power Capsules
- Every pet holds one Power, shown as a glow and particles; swap Powers between pets from the Pets menu
- Every egg and capsule shows its odds before you open it
- Hatch reveal animation, NEW! tags, and a server-wide shout for Legendary, Mythic and Shiny finds
- Pet Index and Power Index track your collection
- Guard power and combat Powers are tracked now; they fight bugs once Swarm Weekend is built
- Tune everything in `src/shared/Pets.lua` and `src/shared/Powers.lua`

## Daily play

- 7-day login calendar (free Power Capsule on day 5, free Forest Egg on day 7). A missed day pauses the streak instead of resetting it.
- 3 daily quests that scale with progress, plus a bonus Power Capsule for finishing all 3
- Weather every 15 minutes (Rain, Thunderstorm, Golden Hour, rare Rainbow) that boosts mutations server-wide
- Days reset at 00:00 UTC. Tune it all in `src/shared/Daily.lua`

## Bug swarms, Meteor Shower and store

- **The opening:** a new player starts right beside their soil with only the essentials on screen. The first Carrot is ready in 5 seconds and always comes out Shocked, then the bugs invade (or after 30 seconds if nothing is planted). They get one free Meteor Shower to wipe the bugs out, and the menus appear once it is over. Opening bugs never eat anything, and if the player does nothing they leave after 75 seconds.
- **Weekend waves:** every 30 minutes on Saturday and Sunday (UTC), Aphids, Beetles, Locusts and flying Hornets attack every online player's plot. Tap bugs to swat them; equipped Guard pets and combat Powers (lasers, freeze, fire, chain lightning) fight automatically. Kills pay Bug Shells.
- **Teamwork:** anyone can swat bugs in any garden. Stand in a friend's garden and your pets fight there too. Helpers earn the same Bug Shells per kill plus 250 Coins per garden defended, and the owner loses nothing.
- **Fair-play limits:** a swarm eats at most half of a garden's plants (or 3, if that is more) and never Legendary or Mythic plants. Swarm bugs bite players, but being knocked out costs nothing: you respawn at your garden. Swarms get tougher with the garden owner's level, and the opening attack is unaffected.
- **Meteor Shower:** clears a whole wave. Sold for Robux, with an optional rewarded ad button when Roblox has an ad available.
- **Starter Pack:** offered once after the first sale; fixed contents, no random rolls.
- A goal hint above the hotbar always tells players what to do next, and the HUD scales down on phones.

### Turning on the store

1. Publish the game, then open Creator Dashboard > your game > Monetization > Developer Products.
2. Create **Meteor Shower** (49 Robux) and **Starter Pack** (99 Robux).
3. Paste each product's ID into `src/shared/Products.lua`. While an ID is 0, that purchase stays hidden.
4. Rewarded ads need 2,000+ monthly visitors, ID verification and 2-step verification on the publisher account. The ad button appears by itself once Roblox reports an ad is available.

## Run it in Roblox Studio

You need [Roblox Studio](https://create.roblox.com/) and [Rojo](https://rojo.space/), which syncs these files into Studio.

1. Install the Rojo plugin in Studio: open Studio, go to the Toolbox, search "Rojo", and install the plugin by rojo-rbx. Or follow https://rojo.space/docs/v7/getting-started/installation/.
2. Install the Rojo command line tool. The easiest way is [Rokit](https://github.com/rojo-rbx/rokit): install Rokit, then run `rokit install` in this folder. That installs the Rojo version pinned in `rokit.toml`.
3. Clone this repo and run `rojo serve` in its folder.
4. In Studio, create a new **Baseplate** place, open the Rojo plugin, and click **Connect**.
5. Press **Play**. You spawn at your garden with 3 Carrot seeds and 50 Coins.
6. To test saving in Studio: Game Settings > Security > turn on **Enable Studio Access to API Services**. The place must be published first.

Controls: click a seed in the bottom hotbar, walk to a soil tile and press **E** to plant or harvest. Walk to the Seed Shop or Market stand in the middle of the map and press **E**. The **My Garden** button teleports you home.

## Code layout

| Path | In Studio | What it does |
| --- | --- | --- |
| `src/shared/Seeds.lua` | ReplicatedStorage.Shared | Every seed: price, grow time, sell value, shop chance |
| `src/shared/Mutations.lua` | ReplicatedStorage.Shared | Mutation chances and multipliers |
| `src/shared/GameConfig.lua` | ReplicatedStorage.Shared | Tuning values and the Swarm Weekend check |
| `src/server/Main.server.lua` | ServerScriptService.Server | Boots the game, remotes, player join and leave |
| `src/server/Services/` | ServerScriptService.Server | World, DataService, ShopService, PlotService |
| `src/shared/Pets.lua` | ReplicatedStorage.Shared | Pets, eggs, odds |
| `src/shared/Powers.lua` | ReplicatedStorage.Shared | Powers, capsules, combined pet boosts |
| `src/server/Services/PetService.lua` | ServerScriptService.Server | Hatching, equipping, followers, Pet Index |
| `src/client/Hud.client.lua` | StarterPlayerScripts.Client | HUD, seed hotbar, Seed Shop window, toasts |
| `src/server/Services/DailyService.lua` | ServerScriptService.Server | Login calendar and daily quests |
| `src/server/Services/WeatherService.lua` | ServerScriptService.Server | Weather events |
| `src/client/Daily.client.lua` | StarterPlayerScripts.Client | Daily menu and weather banner |
| `src/shared/Bugs.lua`, `src/shared/Products.lua` | ReplicatedStorage.Shared | Bug and wave tuning; Robux product IDs |
| `src/server/Services/BugService.lua` | ServerScriptService.Server | Invasion opening, weekend waves, pet combat, Meteor Shower |
| `src/server/Services/StoreService.lua` | ServerScriptService.Server | Purchases and rewarded ads |
| `src/client/Swarm.client.lua` | StarterPlayerScripts.Client | Bug counter, Meteor button, Starter Pack offer |
| `src/client/Pets.client.lua` | StarterPlayerScripts.Client | Egg odds window, hatch reveal, My Pets window |

To rebalance the game, edit `Seeds.lua`, `Mutations.lua` and `GameConfig.lua`.

## Next milestones

1. Bug Queen boss and the Bug Shell event shop
2. Gamepasses (Fast Grow, Auto-Sell) and a Robux egg with an odds screen and PolicyService checks, per Roblox's [paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items)
3. Land expansion, sprinklers, Collection book UI
4. Real 3D models, sounds, icon and thumbnail
