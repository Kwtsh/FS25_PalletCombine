# Pallet Combine

A script mod for Farming Simulator 25 that combines the partial pallets in your pallet storage, so you have fewer single pallets to take out one by one.

## What it does

At half past every in-game hour (00:30, 01:30, 02:30 and so on), the mod moves the contents of partial pallets together. Each group is left with full pallets and at most one partial pallet. The total amount stays the same.

For example:

| Before | After |
| --- | --- |
| 4 × 1,000 l | 21 × 1,000 l |
| 1 × 67 l, 907 l, 918 l, 919 l, 920 l and 924 l ... etc | 1 × 38 l |

## Which pallets are combined

Only pallets with the same pallet type, contents, owner and configuration.

- Big bags are included.
- Pallets added by other mods work if their capacity can be read from the pallet file.
- Full pallets, pallets with a fill level of zero and bales are not changed.

## Why at half past

Production and distribution usually move goods on the hour. Waiting until half past lets that happen first, so the mod tidies up what is left. If something takes from a pallet later, the next run tidies it again.

## How to use it

Enable the mod. There is nothing to place or set up. If a storage menu is open while pallets are combined, close it and open it again before taking pallets out.

## Reporting problems

Open an [issue](https://github.com/Kwtsh/FS25_PalletCombine/issues) and attach your `log.txt`, found in `Documents/My Games/FarmingSimulator2025`. Please include:

- what you expected to happen and what happened instead
- the storage you were using
- whether you were playing single player or multiplayer
- any other mods that change pallets, storage or distribution

The mod's lines in the log start with `[PalletCombine]`.
