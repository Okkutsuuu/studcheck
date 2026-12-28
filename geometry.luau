local Geometry = {}
local abs, sqrt = math.abs, math.sqrt
local function finite(x)
    return x == x and abs(x) < math.huge
end
local function xyz(v)
    return {v.X, v.Y, v.Z}
end
local function dot(a, b)
    return a[1]*b[1] + a[2]*b[2] + a[3]*b[3]
end
local function cross(a, b)
    return a[2]*b[3] - a[3]*b[2],
           a[3]*b[1] - a[1]*b[3],
           a[1]*b[2] - a[2]*b[1]
end

function Geometry.snapshot(p)
    local f, size = p.CFrame, p.Size
    local a = {
        c = xyz(f.Position), h = {size.X/2, size.Y/2, size.Z/2},
        xyz(f.RightVector), xyz(f.UpVector), xyz(f.LookVector)
    }
    for i = 1, 3 do
        if not finite(a.c[i]) or not finite(a.h[i]) or a.h[i] <= 0 then
            return nil
        end
        for j = 1, 3 do
            if not finite(a[i][j]) then return nil end
        end
        if abs(dot(a[i], a[i]) - 1) > 1e-5 then return nil end
        for j = 1, i-1 do
            if abs(dot(a[i], a[j])) > 1e-5 then return nil end
        end
    end
    local x, y, z = cross(a[1], a[2])
    local l = a[3]
    if abs(x+l[1]) > 1e-5 or abs(y+l[2]) > 1e-5 or abs(z+l[3]) > 1e-5 then
        return nil
    end
    return a
end

local function radius(a, x, y, z)
    local r, u, l, h = a[1], a[2], a[3], a.h
    return abs(r[1]*x + r[2]*y + r[3]*z)*h[1]
         + abs(u[1]*x + u[2]*y + u[3]*z)*h[2]
         + abs(l[1]*x + l[2]*y + l[3]*z)*h[3]
end

function Geometry.test(a, b, cutoff)
    if not a or not b then return "uncertain" end
    local dx, dy, dz = a.c[1]-b.c[1], a.c[2]-b.c[2], a.c[3]-b.c[3]
    local best, winner, nx, ny, nz = math.huge, -1, 0, 0, 0
    for k = 0, 14 do
        local x, y, z
        if k < 6 then
            local v = if k < 3 then a[k+1] else b[k-2]
            x, y, z = v[1], v[2], v[3]
        else
            local t = k - 6
            x, y, z = cross(a[t//3 + 1], b[t%3 + 1])
        end
        local len2 = x*x + y*y + z*z
        if k >= 6 and len2 == 0 then continue end
        if not finite(len2) or len2 <= 1e-20 then return "uncertain" end
        local inv = 1/sqrt(len2)
        x, y, z = x*inv, y*inv, z*inv
        local signed = dx*x + dy*y + dz*z
        local m = radius(a,x,y,z) + radius(b,x,y,z) - abs(signed)
        if not finite(m) then return "uncertain" end
        if cutoff ~= nil and m <= cutoff then return "reject" end
        if m < best then
            best, winner = m, k
            local sign = if signed < 0 then -1 else 1
            nx, ny, nz = x*sign, y*sign, z*sign
        end
    end
    return "full", best, winner, nx, ny, nz
end
return Geometry
