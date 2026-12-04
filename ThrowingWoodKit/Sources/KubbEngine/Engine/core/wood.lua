-- The pieces as 3D models: each kubb, the king and each baton one block of wood in the
-- shape the engine plays (core/body.lua, the faithful pieces of tune/faithful.lua), with
-- its paint laid on that one surface as flat areas of colour, never a second solid over
-- it (Jamie, 2026-12-04: "the king is one piece of wood and it might be painted"; "we
-- should assume there are other real 3D users in the future so the models themselves
-- should be in the engine"). A client that draws in 3D builds its mesh from wood.block
-- or wood.baton and fills its pictures from wood.paint; one that draws flat reads the
-- same sets (wood.sets). Pure Lua, no playdate.*; nothing in the physics reads it.
--
--   wood.EASE                        m: how much the two ends' edges are eased (drawn only:
--                                    the engine's box keeps square ends)
--   wood.block(w, h, bevel)          a kubb or the king standing on its foot, centred
--   wood.baton(length, r, rim, n, k) a baton along its axis, centred, its ends' rims rounded
--   wood.layout(w, bevel)            where each of a block's eight sides falls in u
--   wood.sets[id]                    a kubb set's paint, or nil for plain wood (classic)
--   wood.paint(kind, set, look, team, size)  a piece's paint in a scene look
--   wood.piece(kind, set, look, team)        mesh, paint and size, from the pieces in force
--
-- A mesh, in the engine's local frame (z the long axis, as core/body has it):
--   { positions = { x, y, z, x, y, z, ... }, normals = { ... }, uvs = { u, v, ... },
--     indices = { i, j, k, ... } (0-based, three per triangle, counter-clockwise seen from
--     outside), parts = { p, ... } (one per triangle: 0 the sides, 1 the top end, 2 the
--     foot) }. One vertex per corner of each flat face, so faces stay crisp; the baton's
--   side is smooth. On a block's sides u runs once round it (wood.layout) and v from the
--   foot (0) to the top (1); on each end u and v are x and y across it (0 to 1). On a
--   baton u runs round it and v from one end (0) to the other (1).
--
-- A paint: { light = "lit" (shaded by the scene) or "unlit" (its colours as they are),
--   roughness, sides = { base, rects }, top = { base, rects }, foot = { base, rects } },
--   each rect { u0, u1, v0, v1, rgb } in that part's u and v, painted in order over the
--   base colour. Colours are 0xrrggbb integers. A baton's paint has `sides` only.
import "core/tw"
import "core/body"

local sqrt, sin, cos, pi = math.sqrt, math.sin, math.cos, math.pi
local min, max, abs = math.min, math.max, math.abs

local wood = {}

wood.EASE = 0.0015

-- The cross-section of a box 2a across, its corners cut c each way, as { x, y } pairs,
-- counter-clockwise from the +x face's near end: point 2k to 2k+1 is a face, 2k+1 to
-- 2k+2 a chamfer.
local function octagon(a, c)
	return {
		{ a, -a + c }, { a, a - c }, { a - c, a }, { -a + c, a },
		{ -a, a - c }, { -a, -a + c }, { -a + c, -a }, { a - c, -a },
	}
end

local function normalize(x, y, z)
	local l = sqrt(x * x + y * y + z * z)
	return x / l, y / l, z / l
end

local function newMesh()
	return { positions = {}, normals = {}, uvs = {}, indices = {}, parts = {} }
end

-- A flat convex polygon (corners { x, y, z }, uv { u, v }, in order either way round),
-- wound to face (ox, oy, oz).
local function face(m, corners, uv, ox, oy, oz, part)
	local a, b, c = corners[1], corners[2], corners[3]
	local ux, uy, uz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local vx, vy, vz = c[1] - a[1], c[2] - a[2], c[3] - a[3]
	local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
	local n = #corners
	local order = {}
	if nx * ox + ny * oy + nz * oz < 0 then
		for i = n, 1, -1 do order[#order + 1] = i end
	else
		for i = 1, n do order[#order + 1] = i end
	end
	local fx, fy, fz = normalize(ox, oy, oz)
	local base = #m.positions // 3
	for _, i in ipairs(order) do
		local p, t = corners[i], uv[i]
		local P, N, U = m.positions, m.normals, m.uvs
		P[#P + 1], P[#P + 2], P[#P + 3] = p[1], p[2], p[3]
		N[#N + 1], N[#N + 2], N[#N + 3] = fx, fy, fz
		U[#U + 1], U[#U + 2] = t[1], t[2]
	end
	for i = 1, n - 2 do
		local I = m.indices
		I[#I + 1], I[#I + 2], I[#I + 3] = base, base + i, base + i + 1
		m.parts[#m.parts + 1] = part
	end
end

-- Where each of a block's eight sides falls in u, by its true width round the piece, so
-- paint keeps its size on the faces and on the chamfers: { edges = { u at the start of
-- side 0 .. 7, then 1 }, face = a face's width, chamfer = a chamfer's width (m),
-- total = the way round (m) }. Even sides are faces, odd sides chamfers.
function wood.layout(w, c)
	local f, ch = w - 2 * c, c * sqrt(2)
	local total = 4 * (f + ch)
	local edges, u = { 0 }, 0
	for i = 0, 7 do
		u = u + ((i % 2 == 0) and f or ch) / total
		edges[#edges + 1] = (i == 7) and 1 or u
	end
	return { edges = edges, face = f, chamfer = ch, total = total }
end

-- The chamfer a mesh is cut with: the piece's own, at least half a millimetre (a square
-- piece is drawn with that hairline, so its sides stay eight), at most a quarter across.
local function cut(w, bevel) return max(min(bevel or 0, w / 4), 0.0005) end

function wood.block(w, h, bevel)
	local a, e = w / 2, min(wood.EASE, h / 4)
	local c = cut(w, bevel)
	local L = wood.layout(w, c)
	local outer = octagon(a, c)
	-- the end's face: every side moved in by e (the chamfer's line e further in too)
	local inner = octagon(a - e, max(c - e * (2 - sqrt(2)), 0.0002))
	local m = newMesh()
	local z0, z1 = -h / 2, h / 2
	local function p(q, z) return { q[1], q[2], z } end
	for i = 1, 8 do
		local j = i % 8 + 1
		local u0, u1 = L.edges[i], L.edges[i + 1]
		local ox, oy = normalize((outer[i][1] + outer[j][1]) / 2, (outer[i][2] + outer[j][2]) / 2, 0)
		face(m, { p(outer[i], z0 + e), p(outer[j], z0 + e), p(outer[j], z1 - e), p(outer[i], z1 - e) },
			{ { u0, e / h }, { u1, e / h }, { u1, 1 - e / h }, { u0, 1 - e / h } }, ox, oy, 0, 0)
		-- the eased edges at the top and the foot
		face(m, { p(outer[i], z1 - e), p(outer[j], z1 - e), p(inner[j], z1), p(inner[i], z1) },
			{ { u0, 1 - e / h }, { u1, 1 - e / h }, { u1, 1 }, { u0, 1 } }, ox, oy, 1, 0)
		face(m, { p(outer[i], z0 + e), p(outer[j], z0 + e), p(inner[j], z0), p(inner[i], z0) },
			{ { u0, e / h }, { u1, e / h }, { u1, 0 }, { u0, 0 } }, ox, oy, -1, 0)
	end
	local top, foot, uv = {}, {}, {}
	for i = 1, 8 do
		top[i] = p(inner[i], z1)
		foot[i] = p(inner[i], z0)
		uv[i] = { inner[i][1] / w + 0.5, inner[i][2] / w + 0.5 }
	end
	face(m, top, uv, 0, 0, 1, 1)
	face(m, foot, uv, 0, 0, -1, 2)
	return m
end

-- A solid turned cylinder `length` end to end and `r` round, each end a flat face whose
-- rim is rounded by `rim` (a real baton's eased end, not a capsule's dome, not a sharp
-- cut). n segments round it (32), k steps round each rim (4). One part: the sides.
function wood.baton(length, r, rim, n, k)
	n, k = n or 32, k or 4
	local rho = max(min(rim or 0, r * 0.9), 0.0005)
	-- the profile from the foot's rim to the top's: distance from the axis, z, and the
	-- normal's radial and z parts
	local profile = {}
	for s = 0, k do
		local t = s / k * pi / 2 -- 0: the end face, pi/2: the side
		profile[#profile + 1] = { r - rho + rho * sin(t), -length / 2 + rho - rho * cos(t), sin(t), -cos(t) }
	end
	for s = 0, k do
		local t = s / k * pi / 2 -- 0: the side, pi/2: the end face
		profile[#profile + 1] = { r - rho + rho * cos(t), length / 2 - rho + rho * sin(t), cos(t), sin(t) }
	end
	local m = newMesh()
	local P, N, U, I = m.positions, m.normals, m.uvs, m.indices
	local ring = n + 1 -- the seam's column twice, u 0 and 1
	for _, row in ipairs(profile) do
		for s = 0, n do
			local a = s / n * 2 * pi
			local cs, sn = cos(a), sin(a)
			P[#P + 1], P[#P + 2], P[#P + 3] = row[1] * cs, row[1] * sn, row[2]
			local x, y, z = normalize(row[3] * cs, row[3] * sn, row[4])
			N[#N + 1], N[#N + 2], N[#N + 3] = x, y, z
			U[#U + 1], U[#U + 2] = s / n, row[2] / length + 0.5
		end
	end
	for row = 0, #profile - 2 do
		for s = 0, n - 1 do
			local a = row * ring + s
			local b, c = a + 1, a + ring
			local d = c + 1
			-- outward: round the axis counter-clockwise, then up
			I[#I + 1], I[#I + 2], I[#I + 3] = a, b, c
			I[#I + 1], I[#I + 2], I[#I + 3] = b, d, c
			m.parts[#m.parts + 1] = 0
			m.parts[#m.parts + 1] = 0
		end
	end
	-- the two flat ends
	for _, e in ipairs { { -length / 2, -1, 0 }, { length / 2, 1, 1 } } do
		local corners, uv = {}, {}
		for s = 0, n - 1 do
			local a = s / n * 2 * pi
			corners[#corners + 1] = { (r - rho) * cos(a), (r - rho) * sin(a), e[1] }
			uv[#uv + 1] = { s / n, e[3] }
		end
		face(m, corners, uv, 0, 0, e[2], 0)
	end
	return m
end

-- The painted kubb sets (the web's src/render/palette.js SETS, the reference): only the
-- head of a kubb and the king's head are painted; the bodies stay bare wood. Each band
-- { from, to, rgb } as fractions of the piece's height from its foot. detail is what a
-- client may draw on the head band (stars, cross, wave, cheese), emblem the king's mark;
-- the 3D paint does not draw them yet.
wood.sets = {
	nasa = {
		bands = { { 0.74, 1, 0xede9d8 }, { 0.87, 0.97, 0x29425b }, { 0.66, 0.72, 0xcc5237 } },
		head = 0x29425b, detail = "stars", detailRgb = 0xffffff, emblem = "star", emblemRgb = 0xefe4c7,
	},
	usa = {
		bands = { { 0.8, 1, 0x1f3a7a }, { 0.71, 0.75, 0xc8102e }, { 0.62, 0.66, 0xc8102e } },
		head = 0x1f3a7a, detail = "stars", detailRgb = 0xffffff, emblem = "star", emblemRgb = 0xffffff,
	},
	sweden = {
		bands = { { 0.9, 1, 0x006aa7 }, { 0.76, 0.86, 0x006aa7 }, { 0.86, 0.9, 0xfecc02 } },
		head = 0x006aa7, detail = "cross", detailRgb = 0xfecc02, emblem = "cross", emblemRgb = 0xfecc02,
	},
	minnesota = {
		bands = { { 0.76, 1, 0x0b2a55 } },
		head = 0x0b2a55, detail = "wave", detailRgb = 0x7ec8e3, emblem = "northstar", emblemRgb = 0xffffff,
	},
	wisconsin = {
		bands = { { 0.78, 1, 0xf7c33b }, { 0.73, 0.78, 0xc5050c } },
		head = 0xf7c33b, detail = "cheese", detailRgb = 0xd9961a, emblem = "cheese", emblemRgb = 0xd9961a,
	},
}

-- The wood and the scenes' paint.
wood.WOOD = 0xdcb47e
wood.MARS_WOOD = 0xe2c9a0
wood.CROWN = 0xc9a227 -- the king's crown, gold, in the daylit scenes
-- The king's crown as painted: a tooth `crownReach` each way from each corner, `crownDepth`
-- down from the top, round the corner and onto the top. Painted, never cut or stood proud:
-- the king is the engine's box (QA 2026-12-02, Jamie 2026-12-04).
wood.crownReach = 0.022
wood.crownDepth = 0.03
-- A scene's line down the middle of each chamfer (m): Techno's light, Black & White's ink.
wood.edgeLine = { neon = 0.004, bw = 0.003 }
-- Techno (neon): the wood near black, each team's edges lit, the king's in its own colour.
wood.neon = { body = 0x071920, team = { A = 0xffc94a, B = 0xcf8bff }, king = 0xff5c9d, baton = 0x2be4ff }
-- Camping (night): the pieces glow.
wood.night = { kubb = 0x5ff0d2, king = 0xffcf5c, baton = 0xc8d2da, crown = 0xfff0b0 }
-- A baton's rings near each end (Techno's light, Black & White's ink): each ring's middle
-- this far from an end (m), and its width.
wood.ringAt = { 0.004, 0.03 }
wood.ring = 0.006

local function rect(list, u0, u1, v0, v1, rgb)
	list[#list + 1] = { max(u0, 0), min(u1, 1), max(v0, 0), min(v1, 1), rgb }
end

-- A span of u that may run past 0 or 1, as one or two rects.
local function wrapRect(list, u0, u1, v0, v1, rgb)
	if u0 < 0 then rect(list, u0 + 1, 1, v0, v1, rgb); u0 = 0 end
	if u1 > 1 then rect(list, 0, u1 - 1, v0, v1, rgb); u1 = 1 end
	rect(list, u0, u1, v0, v1, rgb)
end

local function block(king, set, look, team, w, h, bevel)
	local c = cut(w, bevel)
	local L = wood.layout(w, c)
	local light, roughness, body, crown = "lit", 0.72, wood.WOOD, wood.CROWN
	local edge, bands = nil, {}
	if look == "night" then
		light, roughness, body, crown = "unlit", 1, king and wood.night.king or wood.night.kubb, wood.night.crown
	elseif look == "bw" then
		light, roughness, body, crown = "unlit", 1, 0xffffff, 0x000000
		edge = { 0x000000, wood.edgeLine.bw }
	elseif look == "neon" then
		light, roughness, body, crown = "unlit", 0.3, wood.neon.body, wood.neon.king
		edge = { king and wood.neon.king or (wood.neon.team[team or "A"] or wood.neon.team.A), wood.edgeLine.neon }
	else
		if look == "mars" then body = wood.MARS_WOOD end
		local s = wood.sets[set]
		if s then bands = s.bands end
	end
	local sides = { base = body, rects = {} }
	local top = { base = body, rects = {} }
	local foot = { base = body, rects = {} }
	-- the set's bands, widest first as the set lists them; a band to the top paints the top
	for _, b in ipairs(bands) do
		rect(sides.rects, 0, 1, b[1], b[2], b[3])
		if b[2] >= 1 then top.base = b[3] end
	end
	-- a line down the middle of each chamfer, and the eased ends' edges
	if edge then
		local ease = wood.EASE / h
		local half = edge[2] / 2 / L.total
		for k = 0, 3 do
			local mid = (L.edges[2 * k + 2] + L.edges[2 * k + 3]) / 2
			wrapRect(sides.rects, mid - half, mid + half, 0, 1, edge[1])
		end
		rect(sides.rects, 0, 1, 0, ease, edge[1])
		rect(sides.rects, 0, 1, 1 - ease, 1, edge[1])
	end
	if king then
		-- the crown: from each corner's middle, past the chamfer and onto each face to
		-- crownReach from the uncut corner; and a square of it at each corner of the top
		local depth = 1 - wood.crownDepth / h
		local reach = (L.chamfer / 2 + (wood.crownReach - L.chamfer / sqrt(2))) / L.total
		for k = 0, 3 do
			local mid = (L.edges[2 * k + 2] + L.edges[2 * k + 3]) / 2
			wrapRect(sides.rects, mid - reach, mid + reach, depth, 1, crown)
		end
		local r = wood.crownReach / w
		for _, q in ipairs { { 0, r, 0, r }, { 1 - r, 1, 0, r }, { 0, r, 1 - r, 1 }, { 1 - r, 1, 1 - r, 1 } } do
			rect(top.rects, q[1], q[2], q[3], q[4], crown)
		end
	end
	return { light = light, roughness = roughness, sides = sides, top = top, foot = foot }
end

local function baton(look, length)
	local light, roughness, body, ring = "lit", 0.72, wood.WOOD, nil
	if look == "night" then
		light, roughness, body = "unlit", 1, wood.night.baton
	elseif look == "bw" then
		light, roughness, body, ring = "unlit", 1, 0xffffff, 0x000000
	elseif look == "neon" then
		light, roughness, body, ring = "unlit", 0.3, wood.neon.body, wood.neon.baton
	elseif look == "mars" then
		roughness, body = 0.7, wood.MARS_WOOD
	end
	local sides = { base = body, rects = {} }
	if ring then
		for _, at in ipairs(wood.ringAt) do
			for _, y in ipairs { at, length - at } do
				rect(sides.rects, 0, 1, (y - wood.ring / 2) / length, (y + wood.ring / 2) / length, ring)
			end
		end
	end
	return { light = light, roughness = roughness, sides = sides }
end

-- A piece's paint. kind "kubb", "king" or "baton"; set a wood.sets id (anything else is
-- plain wood); look a scene's look (core/scenes ids: "night", "bw", "neon", "mars"; any
-- other is daylit wood); team "A" or "B" (Techno's kubbs); size { w, h, bevel } for a
-- block, { length } for a baton.
function wood.paint(kind, set, look, team, size)
	if kind == "baton" then return baton(look, size.length) end
	return block(kind == "king", set, look, team, size.w, size.h, size.bevel)
end

-- The pieces as the engine plays them now (core/body's kinds and its tune: the bevel
-- and the baton's rim where the tune turns them on).
function wood.size(kind)
	local k = tw.body.kinds[kind]
	assert(k and kind ~= "stake", "no model for " .. tostring(kind))
	local t = tw.body.tune
	if kind == "baton" then
		return { length = k.length, r = k.r, rim = t.batonEnd > 0 and t.batonRim or k.r }
	end
	return { w = 2 * k.hx, h = 2 * k.hz, bevel = t.bevel > 0 and t.bevelSize or 0 }
end

-- A piece's model: { kind, size, mesh, paint }.
function wood.piece(kind, set, look, team)
	local size = wood.size(kind)
	local mesh
	if kind == "baton" then
		mesh = wood.baton(size.length, size.r, size.rim)
	else
		mesh = wood.block(size.w, size.h, size.bevel)
	end
	return { kind = kind, size = size, mesh = mesh, paint = wood.paint(kind, set, look, team, size) }
end

tw.wood = wood
