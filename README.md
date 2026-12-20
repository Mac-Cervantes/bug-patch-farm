# Bug Patch Farm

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
| `src/client/Pets.client.lua` | StarterPlayerScripts.Client | Egg odds window, hatch reveal, My Pets window |

To rebalance the game, edit `Seeds.lua`, `Mutations.lua` and `GameConfig.lua`.

## Next milestones

2. Progression: land expansion, sprinklers, Collection book UI and bonuses
3. Swarm Weekend: bugs that attack plots, swatter, turrets, Bug Shells, Bug Queen boss
4. Store: gamepasses and developer products, with odds shown on any paid random item and PolicyService checks, per Roblox's [paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items)
5. Polish: phone controls, tutorial, sounds, icon and thumbnail
