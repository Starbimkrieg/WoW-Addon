-- The tile board: ground, ledges, cover props, fire and highlights, drawn as projected quads.
local _, ZC = ...
local Camera, Rules, Data = ZC.Camera, ZC.Rules, ZC.Data
local Board = {}
ZC.Board = Board

local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local MEDIA = "Interface\\AddOns\\ZeppelinCommand\\Media\\"
ZC.MEDIA = MEDIA

-- Box props: texture, height in yards, inset. Others are upright sprites: width, height.
local BOXES = {
	crate  = { side = "crate", top = "crate", height = 1.0, inset = 0.14 },
	rubble = { side = "cliff", top = "stone", height = 0.8, inset = 0.03 },
	ruin   = { side = "ruin", top = "stone", height = 2.1, inset = 0.02, tall = true },
	brick  = { side = "masonry", top = "stone", height = 2.1, inset = 0.02, tall = true },
	-- The guild hall. hang: a sprite in front of the box.
	wall   = { side = "timber", top = "timber", height = 2.7, inset = 0 },
	banner_horde = { side = "timber", top = "timber", height = 2.7, inset = 0, hang = "banner_horde" },
	banner_alliance = { side = "timber", top = "timber", height = 2.7, inset = 0, hang = "banner_alliance" },
	bed    = { side = "timber", top = "bed", height = 0.45, inset = 0.06 },
	wartable = { side = "timber", top = "wartable", height = 0.85, inset = 0.02 },
}
local SPRITES = {
	keg  = { texture = "keg", width = 1.35, height = 1.35 },
	rock = { texture = "rock", width = 2.5, height = 2.5, tall = true, land = true },
	log = { texture = "log", width = 2.1, height = 2.1 },
	bush = { texture = "bush", width = 2.1, height = 2.1, leaf = true },
	grave = { texture = "grave", width = 1.8, height = 1.8 },
	fence = { texture = "fence", width = 1.9, height = 1.9 },
	pillar = { texture = "pillar", width = 2.9, height = 2.9, tall = true },
	tent = { texture = "tent", width = 3, height = 2.9, tall = true },
	crystal = { texture = "crystal", width = 2.5, height = 2.5, tall = true, glass = true },
	cactus = { texture = "cactus", width = 1.9, height = 1.9 },
	bones = { texture = "bones", width = 2, height = 2 },
	palm = { texture = "palm", width = 4.0, height = 4.0, tall = true },
	pine = { texture = "pine", width = 3.3, height = 4.3, tall = true },
	banner_horde = { texture = "banner_horde", width = 2, height = 2 },
	banner_alliance = { texture = "banner_alliance", width = 2, height = 2 },
	chest = { texture = "chest", width = 1.5, height = 1.5 },
	anvil = { texture = "anvil", width = 1.5, height = 1.5 },
	totem = { texture = "totem", width = 2, height = 2 },
	soulwell = { texture = "soulwell", width = 2, height = 2 },
	orb = { texture = "orb", width = 1.7, height = 1.7 },
	barrel = { texture = "barrel", width = 1.5, height = 1.5 },
	deadtree = { texture = "deadtree", width = 3.6, height = 4.0, tall = true },
}

local function newTexture(frame, name, layer, sublevel, blend)
	local texture = frame:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(MEDIA .. name)
	if texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(false)
		texture:SetTexelSnappingBias(0)
	end
	if blend then texture:SetBlendMode(blend) end
	return texture
end

-- Corners are {x, y}: upper left, lower left, upper right, lower right.
local function setQuad(board, texture, ul, ll, ur, lr)
	local left, right = min(ul[1], ll[1], ur[1], lr[1]), max(ul[1], ll[1], ur[1], lr[1])
	local bottom, top = min(ul[2], ll[2], ur[2], lr[2]), max(ul[2], ll[2], ur[2], lr[2])
	texture:ClearAllPoints()
	texture:SetPoint("BOTTOMLEFT", board, "BOTTOMLEFT", left, bottom)
	texture:SetSize(max(right - left, 0.01), max(top - bottom, 0.01))
	texture:SetVertexOffset(1, ul[1] - left, ul[2] - top)
	texture:SetVertexOffset(2, ll[1] - left, ll[2] - bottom)
	texture:SetVertexOffset(3, ur[1] - right, ur[2] - top)
	texture:SetVertexOffset(4, lr[1] - right, lr[2] - bottom)
end

local function point(x, y, height, lift)
	local wx, wy, wz = Camera:World(x, y, height)
	local sx, sy = Camera:Project(wx, wy, wz + (lift or 0))
	return { sx, sy }
end
Board.Point = point

function Board:Create(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetClipsChildren(true)
	self.frame = frame
	self.backdrop = frame:CreateTexture(nil, "BACKGROUND")
	self.backdrop:SetTexture(MEDIA .. "backdrop")
	self.backdrop:SetAllPoints()
	self.cells, self.spare = {}, {}
	self.clock = 0
	return frame
end

local function makeCell(self)
	local cell = CreateFrame("Frame", nil, self.frame)
	cell:SetAllPoints(self.frame)
	cell.faceA = newTexture(cell, "cliff", "BACKGROUND", 0)
	cell.faceB = newTexture(cell, "cliff", "BACKGROUND", 0)
	cell.top = newTexture(cell, "grass", "BACKGROUND", 1)
	cell.edge = newTexture(cell, "tile", "BACKGROUND", 2)
	cell.edge:SetVertexColor(0, 0, 0, 0.28)
	cell.mark = newTexture(cell, "tile", "BORDER", 0)
	cell.area = newTexture(cell, "tile", "BORDER", 1, "ADD")
	cell.ring = newTexture(cell, "ring", "BORDER", 2)
	cell.rune = newTexture(cell, "rune", "BORDER", 3)
	cell.rune:SetVertexColor(1, 0.45, 0.15, 0.9)
	cell.dot = newTexture(cell, "dot", "BORDER", 4)
	cell.cursor = newTexture(cell, "tile", "BORDER", 5, "ADD")
	cell.cursor:Hide()
	cell.boxA = newTexture(cell, "crate", "ARTWORK", 0)
	cell.boxB = newTexture(cell, "crate", "ARTWORK", 0)
	cell.boxTop = newTexture(cell, "crate", "ARTWORK", 1)
	cell.sprite = newTexture(cell, "keg", "ARTWORK", 2)
	cell.glow = newTexture(cell, "glow", "OVERLAY", 0, "ADD")
	cell.glow:SetVertexColor(1, 0.45, 0.1, 0.55)
	cell.flame = newTexture(cell, "fire1", "OVERLAY", 1)
	return cell
end

function Board:Load(battle)
	self.map = battle.map
	self.biome = Data.biomes[battle.biome]
	for _, cell in pairs(self.cells) do cell:Hide() self.spare[#self.spare + 1] = cell end
	self.cells, self.order = {}, {}
	for x = 1, self.map.width do
		for y = 1, self.map.height do
			local tile = self.map.tiles[x][y]
			if tile then
			local cell = table.remove(self.spare) or makeCell(self)
			cell:Show()
			cell.wear = tile.object and tile.object.hp and Data.objects[tile.object.kind] and tile.object.hp / Data.objects[tile.object.kind].hp or 1
			cell.x, cell.y, cell.height = x, y, tile.height
			cell.object = tile.object and tile.object.kind
			cell.fire = tile.fire ~= nil
			cell.spin = tile.ground == "planks" and 0 or (x * 7 + y * 13 + x * y) % 4
			cell.tint = tile.tint
			cell.ground = tile.ground
			cell.top:SetTexture(MEDIA .. (tile.ground == "grass" and self.biome.grass or tile.ground))
			local shade = 0.84 + tile.height * 0.08
			local tint = tile.ground == "water" and self.biome.water or tile.ground == "lava" and { 1.15, 1.15, 1.15 } or { 1, 1, 1 }
			cell.top:SetVertexColor(shade * tint[1], shade * tint[2], shade * tint[3])
			for _, key in ipairs({ "mark", "area", "ring", "rune", "dot", "cursor" }) do cell[key]:Hide() end
			cell:SetAlpha(1)
			self.cells[Rules.Key(x, y)] = cell
			self.order[#self.order + 1] = cell
			end
		end
	end
	self:Layout()
end

function Board:Cell(x, y) return self.cells[Rules.Key(x, y)] end

-- Painter's order: 1 is the far corner. Frame levels leave room for a model per rank.
function Board:Rank(x, y)
	local fx, fy = Camera.forwardX, Camera.forwardY
	local dx = fx > 0 and self.map.width - x or x - 1
	local dy = fy > 0 and self.map.height - y or y - 1
	return dx + dy + 1
end

function Board:Level(x, y) return self.frame:GetFrameLevel() + self:Rank(x, y) * 2 end
function Board:TopLevel() return self.frame:GetFrameLevel() + (self.map.width + self.map.height) * 2 + 4 end

local function face(self, texture, name, ax, ay, bx, by, height, low, high, shade)
	texture:SetTexture(MEDIA .. name)
	texture:SetVertexColor(shade, shade, shade)
	texture:Show()
	setQuad(self.frame, texture, point(ax, ay, height, high), point(ax, ay, height, low),
		point(bx, by, height, high), point(bx, by, height, low))
end

function Board:LayoutObject(cell)
	local x, y, h = cell.x, cell.y, cell.height
	local box = BOXES[cell.object]
	local sprite = SPRITES[box and box.hang or cell.object == "tree" and self.biome.tree or not box and cell.object]
	cell.boxA:SetShown(box ~= nil)
	cell.boxB:SetShown(box ~= nil)
	cell.boxTop:SetShown(box ~= nil)
	cell.sprite:SetShown(sprite ~= nil)
	local nx, ny = -Camera.forwardX, -Camera.forwardY -- toward the viewer
	local worn = 0.5 + 0.5 * (cell.wear or 1) -- battered things look darker
	if box then
		local s = 0.5 - box.inset
		-- The two visible sides, each running left to right on screen.
		local ax, ay, bx, by = x + nx * s, y - ny * s, x + nx * s, y + ny * s
		local cx, cy, dx, dy = x - nx * s, y + ny * s, x + nx * s, y + ny * s
		if point(ax, ay, h)[1] > point(bx, by, h)[1] then ax, ay, bx, by = bx, by, ax, ay end
		if point(cx, cy, h)[1] > point(dx, dy, h)[1] then cx, cy, dx, dy = dx, dy, cx, cy end
		face(self, cell.boxA, box.side, ax, ay, bx, by, h, 0, box.height, 0.95 * worn)
		face(self, cell.boxB, box.side, cx, cy, dx, dy, h, 0, box.height, 0.68 * worn)
		cell.boxTop:SetTexture(MEDIA .. box.top)
		cell.boxTop:SetVertexColor(worn, worn, worn)
		setQuad(self.frame, cell.boxTop, point(x - s, y + s, h, box.height), point(x - s, y - s, h, box.height),
			point(x + s, y + s, h, box.height), point(x + s, y - s, h, box.height))
	end
	if sprite then
		local tint = cell.tint or sprite.land and self.biome.rock or sprite.leaf and self.biome.leaf or sprite.glass and self.biome.glass or { 1, 1, 1 }
		cell.sprite:SetTexture(MEDIA .. sprite.texture)
		cell.sprite:SetVertexColor(tint[1] * worn, tint[2] * worn, tint[3] * worn)
		self:Stand(cell.sprite, x, y, h, sprite.width, sprite.height, 0.06)
	end
	cell.tall = (box or sprite) and (box or sprite).tall
end

-- Place a texture upright, facing the camera, its base on the tile.
function Board:Stand(texture, x, y, height, width, tall, sink)
	local base = point(x, y, height)
	local head = point(x, y, height, 1)
	local yard = (head[2] - base[2]) / math.cos(Camera.PITCH)
	texture:ClearAllPoints()
	texture:SetPoint("BOTTOM", self.frame, "BOTTOMLEFT", base[1], base[2] - tall * yard * (sink or 0))
	texture:SetSize(width * yard, tall * yard)
	return yard
end

function Board:LayoutCell(cell)
	local x, y, h = cell.x, cell.y, cell.height
	local frame = self.frame
	cell:SetFrameLevel(self:Level(x, y))
	local c = { point(x - .5, y + .5, h), point(x - .5, y - .5, h), point(x + .5, y - .5, h), point(x + .5, y + .5, h) }
	cell.corners = c
	local s = cell.spin
	local function spun(i) return c[(i + s - 1) % 4 + 1] end
	setQuad(frame, cell.top, spun(1), spun(2), spun(4), spun(3))
	setQuad(frame, cell.edge, c[1], c[2], c[4], c[3])
	setQuad(frame, cell.mark, c[1], c[2], c[4], c[3])
	setQuad(frame, cell.area, c[1], c[2], c[4], c[3])
	setQuad(frame, cell.cursor, c[1], c[2], c[4], c[3])
	setQuad(frame, cell.ring, c[1], c[2], c[4], c[3])
	setQuad(frame, cell.rune, c[1], c[2], c[4], c[3])
	local d = 0.13
	setQuad(frame, cell.dot, point(x - d, y + d, h), point(x - d, y - d, h), point(x + d, y + d, h), point(x + d, y - d, h))

	-- Ledge faces down to the lower neighbour, or the skirt at the map's edge.
	local nx, ny = -Camera.forwardX, -Camera.forwardY
	local function drop(texture, ox, oy, ax, ay, bx, by, shade)
		local neighbour = Rules.Tile(self.map, x + ox, y + oy)
		local depth = neighbour and (h - neighbour.height) * Camera.LEVEL or h * Camera.LEVEL + 1.1
		if depth <= 0 then texture:Hide() return end
		if point(ax, ay, h)[1] > point(bx, by, h)[1] then ax, ay, bx, by = bx, by, ax, ay end
		face(self, texture, (neighbour or h > 0) and "cliff" or "earth", ax, ay, bx, by, h, -depth, 0, shade)
	end
	drop(cell.faceA, nx, 0, x + nx * .5, y - .5, x + nx * .5, y + .5, 0.9)
	drop(cell.faceB, 0, ny, x - .5, y + ny * .5, x + .5, y + ny * .5, 0.62)

	self:LayoutObject(cell)
	cell.flame:SetShown(cell.fire)
	cell.glow:SetShown(cell.fire)
	if cell.fire then
		self:Stand(cell.flame, x, y, h, 1.3, 1.2)
		self:Stand(cell.glow, x, y, h, 3, 2.6, 0.35)
	end
end

function Board:Layout()
	for _, cell in ipairs(self.order) do self:LayoutCell(cell) end
	table.sort(self.order, function(a, b)
		local ra, rb = self:Rank(a.x, a.y), self:Rank(b.x, b.y)
		if ra ~= rb then return ra > rb end
		return a.x < b.x
	end)
end

function Board:SetObject(x, y, kind)
	local cell = self:Cell(x, y)
	cell.object, cell.wear = kind, 1
	self:LayoutObject(cell)
end

-- share: how much of its strength is left, 0 to 1.
function Board:SetWear(x, y, share)
	local cell = self:Cell(x, y)
	cell.wear = share or 1
	self:LayoutObject(cell)
end

function Board:SetFire(x, y, on)
	local cell = self:Cell(x, y)
	cell.fire = on
	self:LayoutCell(cell)
end

function Board:SetTrap(x, y, on) self:Cell(x, y).rune:SetShown(on) end

-- Fade tall props that stand in front of someone.
function Board:Reveal(units)
	for _, cell in ipairs(self.order) do
		if cell.tall then
			local hides = false
			for _, unit in ipairs(units) do
				local dx, dy = (unit.x - cell.x) * Camera.forwardX, (unit.y - cell.y) * Camera.forwardY
				if dx >= 0 and dy >= 0 and dx + dy > 0 and dx <= 1 and dy <= 1 then hides = true end
			end
			local alpha = hides and 0.45 or 1
			for _, key in ipairs({ "boxA", "boxB", "boxTop", "sprite" }) do cell[key]:SetAlpha(alpha) end
		end
	end
end

function Board:ClearMarks()
	for _, cell in ipairs(self.order) do
		cell.mark:Hide() cell.area:Hide() cell.dot:Hide()
	end
end

function Board:Mark(x, y, key, r, g, b, a)
	local cell = self:Cell(x, y)
	if not cell then return end
	cell[key]:SetVertexColor(r, g, b, a or 1)
	cell[key]:Show()
end

-- Outline of the tile under the mouse, so it is always clear what a click will hit.
function Board:SetCursor(x, y, r, g, b)
	if self.pointed then self.pointed.cursor:Hide() self.pointed = nil end
	local cell = x and self:Cell(x, y)
	if not cell then return end
	cell.cursor:SetVertexColor(r, g, b, 1)
	cell.cursor:Show()
	self.pointed = cell
end

function Board:ClearRings()
	for _, cell in ipairs(self.order) do cell.ring:Hide() end
end

local function inside(px, py, corners)
	local sign -- nil until known; false is a real answer (the other winding)
	for i = 1, 4 do
		local a, b = corners[i], corners[i % 4 + 1]
		local cross = (b[1] - a[1]) * (py - a[2]) - (b[2] - a[2]) * (px - a[1])
		if cross ~= 0 then
			if sign ~= nil and (cross > 0) ~= sign then return false end
			sign = cross > 0
		end
	end
	return true
end

-- Which tile is under a board position. Nearest tiles win, so ledges hide what is behind.
function Board:Pick(px, py)
	for _, cell in ipairs(self.order) do
		if inside(px, py, cell.corners) then return cell.x, cell.y end
	end
end

function Board:Animate(elapsed)
	self.clock = self.clock + elapsed
	local frame = floor(self.clock * 7) % 2 + 1
	if frame ~= self.flameFrame then
		self.flameFrame = frame
		for _, cell in ipairs(self.order) do
			if cell.fire then
				cell.flame:SetTexture(MEDIA .. "fire" .. ((frame + cell.spin) % 2 + 1))
				cell.glow:SetAlpha(0.4 + 0.15 * frame)
			end
		end
	end
end
