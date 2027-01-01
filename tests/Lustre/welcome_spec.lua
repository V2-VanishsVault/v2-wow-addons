-- The window for the welcome, the news and the overlaps (ADR-0198), on Lustre's copy of it, and what Lustre gives it.
local Checks = dofile("tests/lib/welcome_checks.lua")

Checks.run({ describe = describe, it = it, assert = assert, Harness = Harness }, "addons/Lustre/Welcome/Window.lua")
