-- The previous renderer upscaled 48 x 48 art. Exercise the actual replacement
-- at 720p, 1080p, 1440p and larger screen coordinates.
local masks = dofile("hooks/crew_icon_masks.lua")
HenchmenU37 = {}
dofile("hooks/crew_icon_art.lua")(masks)
Color = {white = {}}
local scale = 1
local offset_x, offset_y = 7.25, 12.75
managers = {gui_data = {safe_scaled_size = function()
    return {w = 1200, on_screen_width = 1200 * scale, x = offset_x, y = offset_y}
end}}
local function round(n) return math.floor(n + 0.5) end
local function panel(w,h,origin_x,origin_y)
    local p = {width=w,height=h,worldx=origin_x,worldy=origin_y,rects={}}
    function p:w() return self.width end
    function p:h() return self.height end
    function p:world_x() return self.worldx end
    function p:world_y() return self.worldy end
    function p:set_center(x,y)
        self.worldx = origin_x + x - self.width/2
        self.worldy = origin_y + y - self.height/2
    end
    function p:set_world_position(x,y) self.worldx,self.worldy=x,y end
    function p:panel(cfg) return panel(cfg.w,cfg.h,self.worldx,self.worldy) end
    function p:rect(r) self.rects[#self.rects+1]=r end
    function p:remove() end
    return p
end

local function raster(id, size)
    local parent=panel(300,200,10.15,12.41)
    local icon=assert(HenchmenU37.create_crew_art(parent,id,size,1))
    local n=round(size*scale)
    assert(math.abs(icon:w()*scale-n)<1e-6)
    local wx,wy=icon:world_x()*scale+offset_x,icon:world_y()*scale+offset_y
    assert(math.abs(wx-round(wx))<1e-6 and math.abs(wy-round(wy))<1e-6)
    local pixels={}
    for _,r in ipairs(icon.rects) do
        assert(r.color==Color.white and r.alpha>0 and r.alpha<=1)
        local x,y=round(r.x*scale),round(r.y*scale)
        local x2,y2=round((r.x+r.w)*scale),round((r.y+r.h)*scale)
        assert(x>=0 and y>=0 and x2<=n and y2<=n and x2>x and y2>y)
        assert(math.abs(r.x*scale-x)<1e-6 and math.abs(r.y*scale-y)<1e-6)
        for py=y,y2-1 do
            for px=x,x2-1 do
                local k=py*n+px+1
                assert(not pixels[k],"overlapping alpha geometry")
                pixels[k]=r.alpha*255
            end
        end
    end
    assert(#icon.rects<=4000,"too many native rectangles")
    return pixels,n,#icon.rects
end

local max_rects, total_rects=0,0
for id,hex in pairs(masks) do
    local source=hex:gsub("%s",""):gsub("%x%x",function(p) return string.char(tonumber(p,16)) end)
    assert(#source==128*128)
    scale=2
    local p,n,count=raster(id,64)
    assert(n==128)
    max_rects=math.max(max_rects,count)
    total_rects=total_rects+count
    -- Every source pixel remains present at its original grid position;
    -- 31 alpha intervals introduce at most half an alpha step of error.
    for i=1,n*n do assert(math.abs((p[i] or 0)-source:byte(i))<=255/62+0.00001,id) end
    -- Half-resolution box filter, not nearest-neighbor sampling.
    scale=1
    p,n=raster(id,64)
    for y=0,n-1 do
        for x=0,n-1 do
            local i=2*y*128+2*x+1
            local expected=(source:byte(i)+source:byte(i+1)+source:byte(i+128)+source:byte(i+129))/4
            assert(math.abs((p[y*n+x+1] or 0)-expected)<=255/62+0.00001,id)
        end
    end
    scale=1.5
    local a,an=raster(id,64.2)
    local b,bn=raster(id,64.2)
    assert(an==96 and bn==an)
    for i=1,an*an do assert(a[i]==b[i]) end
    scale=2.4
    local high,hn=raster(id,80)
    assert(hn==192 and next(high))
end
print("PASS: 18 source-resolution masks, 720p/1080p/1440p screen grids, area filtering, bounded cache, no overlaps; max rects",max_rects,"total",total_rects)
