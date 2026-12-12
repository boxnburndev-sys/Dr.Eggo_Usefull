# Dr.Eggo_Usefull

Roblox systems I reuse between projects. Take whatever you need.

Discord: Dr.Eggo
Roblox: kruiwagen17

```
Data/
  ProfileStore.lua      session locked datastore saving
Networking/
  Net.lua               remote rate limits + argument checks
  CrossServer.lua       MessagingService with chunking for big payloads
Security/
  MovementCheck.lua     server side speed / teleport checks
Trading/
  TradeService.lua      two player trading
Client/
  Streamer.lua          distance culling for detail models
  EffectPool.lua        reuses effects instead of cloning every hit
Examples/
  Server.server.lua
  Client.client.lua
```

## Setup

- Server modules (ProfileStore, MovementCheck, TradeService, CrossServer) go in `ServerScriptService.Modules`
- Shared/client modules (Net, Streamer, EffectPool) go in `ReplicatedStorage.Modules`
- Make a `Remotes` folder in ReplicatedStorage with these RemoteEvents: `TradeUpdate`, `TradeRequest`, `TradeRespond`, `TradeSetItem`, `TradeSetCoins`, `TradeReady`, `TradeCancel`, `Impact`
- Make an empty `StreamedOut` folder in ReplicatedStorage for the streamer
- Tag static decoration with `Streamed`
- Turn on Studio Access to API Services if you want saving to work in Studio

## Notes

**ProfileStore** locks each profile to the server that loaded it so server hopping can't overwrite data. A lock older than 30 min is treated as a crashed server and gets taken over. Autosaves every 2 min, releases everything on shutdown and fills in missing keys from the template.

**Net** gives each remote its own token bucket per player and checks argument types. No NaN/inf numbers, strings capped at 200 chars.

```lua
Net.on("BuyItem", { args = { "string", "number" }, rate = 3 }, function(player, itemId, amount)
end)
```

**CrossServer** splits anything over MessagingService's 1KB limit and rebuilds it on the other side, even if chunks arrive out of order.

**MovementCheck** compares distance moved against WalkSpeed every 0.5s, pulls the player back on a fail and kicks after 6 strikes in 30s. Call `MovementCheck:AllowTeleport(player, seconds)` before teleporting someone server side.

**TradeService** resets both ready states whenever an offer changes, has a 3s confirm window and checks both inventories again right before swapping.
