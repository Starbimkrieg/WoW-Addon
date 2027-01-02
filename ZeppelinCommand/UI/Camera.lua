-- One camera shared by the 2D tile board and every 3D model, so both line up.
-- The game is asked how it projects a few points; that answer calibrates our own maths.
local _, ZC = ...
local Camera = {}
ZC.Camera = Camera

local sin, cos, rad, sqrt, tan, abs = math.sin, math.cos, math.rad, math.sqrt, math.tan, math.abs

Camera.TILE = 1.9          -- yards per tile
Camera.LEVEL = 1.15        -- yards per height level
Camera.PITCH = rad(42)
Camera.FOV = 0.6
Camera.turn = 0            -- quarter turns
Camera.zoom = 1
Camera.focus = { x = 0, y = 0, z = 0 }
Camera.distance = 40
Camera.side = -1           -- the client's "right" axis points left; Calibrate flips this if not
Camera.status = "not calibrated"

function Camera:Init(board, map)
	self.board, self.map = board, map
	self.focus.x, self.focus.y, self.focus.z = 0, 0, 0
	self:Update()
end

-- Tile coordinates (may be fractional) to world yards, with the map centred on 0, 0.
function Camera:World(x, y, height)
	return (x - (self.map.width + 1) / 2) * self.TILE, (y - (self.map.height + 1) / 2) * self.TILE,
		(height or 0) * self.LEVEL
end

function Camera:Update()
	local yaw = rad(45 + 90 * self.turn)
	local cp, sp, cy, sy = cos(self.PITCH), sin(self.PITCH), cos(yaw), sin(yaw)
	local f = { cp * cy, cp * sy, -sp }
	local r = { sy, -cy, 0 }
	local u = { sp * cy, sp * sy, cp }
	self.forward, self.right, self.up = f, r, u
	self.forwardX, self.forwardY = cy > 0 and 1 or -1, sy > 0 and 1 or -1
	local distance = self.distance / self.zoom
	self.x = self.focus.x - f[1] * distance
	self.y = self.focus.y - f[2] * distance
	self.z = self.focus.z - f[3] * distance
end

function Camera:Apply(scene)
	local f, r, u = self.forward, self.right, self.up
	local s = self.side
	scene:SetCameraFieldOfView(self.FOV)
	scene:SetCameraNearClip(0.5)
	scene:SetCameraFarClip(400)
	scene:SetCameraPosition(self.x, self.y, self.z)
	scene:SetCameraOrientationByAxisVectors(f[1], f[2], f[3], s * r[1], s * r[2], s * r[3], u[1], u[2], u[3])
	-- Light falls from over the camera's shoulder, so the side we see is the lit one.
	if scene.SetLightDirection then
		local x, y, z = f[1] + r[1] * 0.45, f[2] + r[2] * 0.45, f[3] * 0.9
		local length = sqrt(x * x + y * y + z * z)
		scene:SetLightDirection(x / length, y / length, z / length)
	end
end

local function tangents(self, wx, wy, wz)
	local dx, dy, dz = wx - self.x, wy - self.y, wz - self.z
	local f, r, u = self.forward, self.right, self.up
	local depth = dx * f[1] + dy * f[2] + dz * f[3]
	if depth < 0.1 then depth = 0.1 end
	return (dx * r[1] + dy * r[2]) / depth, (dx * u[1] + dy * u[2] + dz * u[3]) / depth, depth
end

-- World yards to board UI units from the board's bottom left corner.
function Camera:Project(wx, wy, wz)
	local u, v, depth = tangents(self, wx, wy, wz)
	return self.cx + u * self.kx, self.cy + v * self.ky, depth
end

function Camera:Default(why)
	local w, h = self.board:GetSize()
	self.cx, self.cy = w / 2, h / 2
	self.kx = sqrt(w * w + h * h) / 2 / tan(self.FOV / 2) -- field of view measured on the diagonal
	self.ky = self.kx
	self.status = why
end

-- Fit cx, cy, kx, ky to the client's own projection. Returns true when it worked.
function Camera:Calibrate(scene)
	local worked = self:Measure(scene)
	if worked and self.kx < 0 then -- a mirrored picture also turns models inside out
		self.side = -self.side
		worked = self:Measure(scene)
	end
	return worked
end

function Camera:Measure(scene)
	self:Default("estimated (no projection from the client)")
	if not (scene and scene.Project3DPointTo2D) then return false end
	self:Apply(scene)
	local samples = {}
	for _, d in ipairs({ { 6, 6, 0 }, { -6, -6, 0 }, { 6, -6, 1 }, { -6, 6, 1 }, { 0, 0, 2 } }) do
		local wx, wy, wz = self.focus.x + d[1], self.focus.y + d[2], self.focus.z + d[3]
		local ok, px, py = pcall(scene.Project3DPointTo2D, scene, wx, wy, wz)
		if not ok or type(px) ~= "number" or type(py) ~= "number" then return false end
		local u, v = tangents(self, wx, wy, wz)
		samples[#samples + 1] = { u, v, px, py }
	end
	local function fit(i, j)
		local n, sx, sy, sxx, sxy = #samples, 0, 0, 0, 0
		for _, s in ipairs(samples) do
			sx, sy, sxx, sxy = sx + s[i], sy + s[j], sxx + s[i] * s[i], sxy + s[i] * s[j]
		end
		local slope = (n * sxy - sx * sy) / (n * sxx - sx * sx)
		local base = (sy - slope * sx) / n
		local worst = 0
		for _, s in ipairs(samples) do worst = math.max(worst, abs(s[j] - base - slope * s[i])) end
		return slope, base, worst
	end
	local kx, cx, ex = fit(1, 3)
	local ky, cy, ey = fit(2, 4)
	local w, h = self.board:GetSize()
	self.raw = ("raw k %.1f/%.1f c %.1f/%.1f err %.2f/%.2f board %.0fx%.0f scale %.3f"):format(
		kx, ky, cx, cy, ex, ey, w, h, self.board:GetEffectiveScale())
	if not (kx == kx and ky == ky) or abs(kx) < 1 or abs(ky) < 1 or ex > 5 or ey > 5 then
		self.status = "estimated (client projection did not fit)"
		return false
	end
	-- The focus must land mid-board. That tells us which unit the client answered in.
	local scale = self.board:GetEffectiveScale()
	for _, guess in ipairs({ { "pixels", scale }, { "units", 1 } }) do
		local s = guess[2]
		if abs(cx / s - w / 2) < w * 0.04 and abs(cy / s - h / 2) < h * 0.04 then
			self.kx, self.ky, self.cx, self.cy = kx / s, ky / s, cx / s, cy / s
			self.status = "calibrated (" .. guess[1] .. ")"
			return true
		end
	end
	-- Measured from the screen corner instead: keep the size, centre it ourselves.
	self.kx, self.ky = kx / scale, abs(ky) / scale
	self.status = "calibrated (centre assumed)"
	return true
end

-- Pull back until the whole map fits at zoom 1, with room for the ability bar below.
-- The focus that centres it is kept in self.home.
function Camera:Fit()
	local w, h = self.board:GetSize()
	local zoom, oldX, oldY = self.zoom, self.focus.x, self.focus.y
	local fx, fy = self.forward[1] / cos(self.PITCH), self.forward[2] / cos(self.PITCH)
	self.zoom, self.distance = 1, 12
	local corners = {}
	-- The tiles at the rim of the world, whatever its shape.
	for x = 1, self.map.width do
		for y = 1, self.map.height do
			local tile = self.map.tiles[x][y]
			if tile and ZC.Rules.AtEdge(self.map, x, y, 1) then
				for _, d in ipairs({ { -0.5, -0.5 }, { 0.5, -0.5 }, { -0.5, 0.5 }, { 0.5, 0.5 } }) do corners[#corners + 1] = { x + d[1], y + d[2], tile.height } end
			end
		end
	end
	local fits
	repeat
		self.distance = self.distance + 0.5
		-- Slide along the view direction until the near corner sits just above the ability bar.
		local low, high = -30, 30
		for _ = 1, 24 do
			local middle = (low + high) / 2
			self.focus.x, self.focus.y = fx * middle, fy * middle
			self:Update()
			local bottom = h
			for _, c in ipairs(corners) do
				local _, sy, depth = self:Project(self:World(c[1], c[2], 0))
				bottom = math.min(bottom, depth <= 1 and -h or sy)
			end
			if bottom < h * 0.17 then high = middle else low = middle end
		end
		fits = true
		for _, c in ipairs(corners) do
			local wx, wy, wz = self:World(c[1], c[2], c[3])
			local sx, sy = self:Project(wx, wy, wz + 2.2)
			if sx < w * 0.03 or sx > w * 0.97 or sy > h * 0.93 then fits = false end
		end
	until fits or self.distance > 120
	self.home = { x = self.focus.x, y = self.focus.y }
	self.zoom = zoom
	if zoom > 1 then self.focus.x, self.focus.y = oldX, oldY end
	self:Update()
end
