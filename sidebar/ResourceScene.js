.pragma library

function start(c, width) {
    c.reset()
    c.scale(width / 318, 1)
    c.lineJoin = "round"
    c.lineCap = "round"
}

function path(c, points, ink, fill, weight) {
    c.beginPath()
    c.moveTo(points[0], points[1])
    for (let i = 2; i < points.length; i += 2) c.lineTo(points[i], points[i+1])
    if (fill) {
        c.closePath()
        c.fillStyle = fill
        c.fill()
    }
    if (ink) {
        c.strokeStyle = ink
        c.lineWidth = weight || 1
        c.stroke()
    }
}

function glow(c, x, y, radius, ink, opacity) {
    const g = c.createRadialGradient(x,y,0,x,y,radius)
    g.addColorStop(0,ink)
    g.addColorStop(1,"transparent")
    c.globalAlpha = opacity
    c.fillStyle = g
    c.fillRect(x-radius,y-radius,2*radius,2*radius)
    c.globalAlpha = 1
}

// The top is projected at a fixed 2:1 ratio. Shade the two visible faces separately.
function slab(c, x, y, r, h, ink, face, side) {
    const d = r/2
    path(c,[x-r,y,x,y+d,x,y+d+h,x-r,y+h],ink,side,0.8)
    path(c,[x+r,y,x,y+d,x,y+d+h,x+r,y+h],ink,side,0.8)
    path(c,[x+r,y,x,y+d,x,y+d+h,x+r,y+h],null,"#38031223")
    path(c,[x-r,y,x,y-d,x+r,y,x,y+d],ink,face,1)
}

// Use identical projections for the static surfaces and moving parts.
function placeMemory(c) {
    c.translate(-2,-15)
    c.scale(0.65,0.65)
}

function placeCpu(c) {
    c.translate(115,5)
    c.scale(0.64,0.64)
}

function base(c, width) {
    start(c,width)
    lowerBoards(c)
    const cable = c.createLinearGradient(195,125,129,158)
    cable.addColorStop(0,"#78acff")
    cable.addColorStop(1,"#52deb8")
    for (let i=-2;i<=2;++i) {
        const x = 192+i*5, y = 120+i*2.5
        path(c,[x,y,x-74,y+37],cable,null,1.4)
    }
    c.save()
    placeMemory(c)
    memoryBoard(c)
    c.restore()
    placeCpu(c)
    glow(c,159,140,115,"#2983ff",0.5)
    const g = c.createLinearGradient(90,85,218,198)
    g.addColorStop(0,"#1a3454")
    g.addColorStop(0.6,"#284c77")
    g.addColorStop(1,"#173863")
    slab(c,159,139,139,11,"#539df7",g,"#204583")
    slab(c,159,138,82,2,"#659fe9","#182f50","#345e9a")
    for (let i=-2;i<=2;++i) {
        const x = 57+i*8, y = 151+i*4
        path(c,[x,y,x+22,y-11,x+34,y-11,x+47,y-17.5],"#659fde")
        path(c,[318-x,278-y,318-x-22,278-y+11,318-x-34,278-y+11,318-x-47,278-y+17.5],"#659fde")
    }
    path(c,[169,199,281,143],"#5185c4")
    glow(c,232,180,21,"#398cff",0.7)
    path(c,[229,182,235,179],"#91dcff",null,4)
}

function animate(c,width,time,old,values,history,t,memory,blocks,gpuHistory,angle,load) {
    start(c,width)
    lowerActivity(c,time,blocks,gpuHistory,t)
    fan(c,angle,load)
    for (let i=-2;i<=2;++i) {
        const d = ((time*0.4+i*0.23+1)%1)*38
        const x = 177+i*5-d, y = 127.5+i*2.5+d/2
        glow(c,x,y,6,"#67ffe3",0.8)
        path(c,[x-1,y+0.5,x+1,y-0.5],"#d2fff6",null,1.6)
    }
    c.save()
    placeMemory(c)
    memoryWaves(c,time,memory)
    c.restore()
    placeCpu(c)
    for (let i=-2;i<=2;++i) {
        const u = (time*0.48+i*0.24+1)%1
        const x = 57+i*8+u*47
        const y = 151+i*4-Math.min(11,u*23.5)-Math.max(0,u*47-34)/2
        for (const [px,py] of [[x,y],[318-x,278-y]]) {
            glow(c,px,py,8,"#56baff",0.8)
            path(c,[px-1,py+0.5,px+1,py-0.5],"#b8edff",null,2)
        }
    }

    const count = values.length
    const cols = Math.ceil(Math.sqrt(count))
    const rows = count ? Math.ceil(count/cols) : 0
    let index = 0
    for (let row=0;row<rows;++row) {
        for (let col=0;col<cols && index<count;++col) {
            const a = col-(cols-1)/2, b = row-(rows-1)/2
            const x = 159+(a-b)*19, y = 138+(a+b)*9.5
            const load = old.length===count ? old[index]*(1-t)+values[index]*t : values[index]
            const h = 23+load*0.36
            const g = c.createLinearGradient(x,y-h,x,y)
            g.addColorStop(0,"#426fa7")
            g.addColorStop(1,"#1a4481")
            slab(c,x,y-h,15,h,"#7ac9ff","#468ece",g)
            slab(c,x,y-5-load*0.28,14,5+load*0.28,"#67baff","#4eb6ff","#397bf2")
            ++index
        }
    }

    // Only the last segment interpolates. Older points retain their measured heights.
    const points = []
    for (let i=0;i<history.length;++i) {
        const n = history.length-1-i
        const v = n || !i ? history[i] : history[i-1]*(1-t)+history[i]*t
        const u = n ? (n-1+t)*4.8 : 0
        points.push(169+u,199-u/2-v*0.28)
    }
    if (points.length) {
        if (points.length > 2) path(c,points,"#7fc5ff",null,2)
        glow(c,169,points[points.length-1],9,"#5faaff",0.95)
    }
}

function memoryBoard(c) {
    glow(c,159,310,111,"#16d8ab",0.42)
    const face = c.createLinearGradient(80,270,214,359)
    face.addColorStop(0,"#143744")
    face.addColorStop(0.7,"#205856")
    face.addColorStop(1,"#17464b")
    slab(c,159,309,139,10,"#42cfae",face,"#186963")
    for (let i=-2;i<=2;++i) {
        const x = 148+i*7, y = 360+i*3.5
        path(c,[x,y,x+24,y-12,x+24,y-20,x+56,y-36],"#53c9af")
        path(c,[x-1,y,x+1,y],"#73f5cf",null,3)
    }
    for (let i=-2;i<=2;++i) {
        const x = 220+i*6, y = 315-i*3
        path(c,[x-15,y-7.5,x+15,y+7.5],"#7dedd4",null,3)
    }
    slab(c,220,311,26,4,"#90ffe2","#123c47","#277768")
    path(c,[204,311,220,303,236,311,220,319],null,"#379984")
}

function memoryWaves(c,time,memory) {
    if (!isFinite(memory) || memory<=0) return
    // The average ribbon height encodes usage. The ripple is decorative.
    for (let j=0;j<2;++j) {
        const x = 127+j*28, y = 293+j*14
        const edge = []
        for (let k=-61;k<=61;k+=2) {
            const h = memory*(50+8*Math.sin(k*0.103-time*1.8+j*2))
            edge.push(x+k,y-k/2-h)
        }
        const fill = c.createLinearGradient(x,y,x-20*memory,y-40*memory)
        fill.addColorStop(0,"#4031cda7")
        fill.addColorStop(1,j ? "#ea77f9d5" : "#c531cb9b")
        path(c,edge.concat([x+61,y-30.5,x-61,y+30.5]),null,fill)
        path(c,edge,j ? "#aaffec" : "#4de9b3",null,2)
    }
}

function lowerBoards(c) {
    const copper = c.createLinearGradient(60,212,60,308)
    copper.addColorStop(0,"#4ecdb1")
    copper.addColorStop(1,"#ff985c")
    for (let i=-2;i<=2;++i) {
        const x = 53+i*5
        path(c,[x,201,x,253,x-16,269,x-16,327],copper,null,1.2)
        const y = 201+i*5
        path(c,[140,y,180,y+40,202,y+40,238,y+76],"#4eacb6",null,1.2)
    }

    glow(c,81,333,75,"#ff773e",0.42)
    slab(c,81,330,73,8,"#f2956b","#523b38","#86432f")
    slab(c,81,328,46,2,"#c57753","#382c32","#773f35")
    for (let i=0;i<3;++i) {
        const x = 93+i*7, y = 358-i*3.5
        path(c,[x,y,x+11,y-5.5,x+11,y-10,x+24,y-16.5],"#ff9d61")
        path(c,[x-1,y,x+1,y],"#ffbd80",null,2.5)
    }

    glow(c,233,299,79,"#17cadc",0.4)
    slab(c,233,297,76,8,"#4cc5d9","#1c4052","#235367")
    for (let i=0;i<4;++i) {
        const x = 188+i*6, y = 295-i*3
        path(c,[x,y,x+12,y+6,x+23,y+6,x+34,y+11.5],"#4594aa")
    }
    slab(c,241,288,35,7,"#68dbea","#164157","#1f7691")
    c.save()
    c.translate(241,288)
    c.scale(1,0.5)
    c.strokeStyle = "#5de6f5"
    c.beginPath()
    c.arc(0,0,23,0,Math.PI*2)
    c.stroke()
    c.restore()
}

function fan(c,angle,load) {
    c.save()
    c.translate(241,288)
    c.scale(1,0.5)
    c.rotate(angle)
    for (let i=0;i<5;++i) {
        c.rotate(2*Math.PI/5)
        c.beginPath()
        c.moveTo(2,-2)
        c.quadraticCurveTo(9,-13,18,-10)
        c.quadraticCurveTo(22,-6,21,1)
        c.quadraticCurveTo(12,-2,3,3)
        c.fillStyle = "#76ddee"
        c.fill()
    }
    c.beginPath()
    c.arc(0,0,4,0,Math.PI*2)
    c.fillStyle = "#d6ffff"
    c.fill()
    c.restore()
    if (load <= 0) return

    // Air streaks rise from the projected rotor and fade near their tips.
    for (let i=0;i<6;++i) {
        const u = (angle/Math.PI + i/6)%1
        const lane = i%3-1
        const points = []
        for (let j=0;j<=8;++j) {
            const z = u*0.83 + j*0.052
            points.push(241+lane*(10+z*5)+z*z*18+4*Math.sin(6*z+lane),
                        286-z*(22+load*32)+lane*2)
        }
        c.globalAlpha = Math.sin(Math.PI*u)*(0.35+0.6*load)
        path(c,points,"#95faff",null,1.5)
    }
    c.globalAlpha = 1
}

function lowerActivity(c,time,blocks,gpu,t) {
    for (let i=-2;i<=2;++i) {
        const u = (time*0.37+i*0.21+1)%1
        const d = u*80
        const x = 53+i*5-Math.max(0,Math.min(16,d-33))
        const y = 220+d
        const a = 158+u*58
        const b = 219+i*5+Math.min(22,a-158)+Math.max(0,a-202)
        for (const [px,py,ink] of [[x,y,"#ff985a"],[a,b,"#5ceaf4"]]) {
            glow(c,px,py,7,ink,0.8)
            path(c,[px,py-1,px,py+1],ink,null,2.5)
        }
    }
    for (let i=0;i<blocks;++i) {
        const f = Math.min(1,blocks-i)
        c.globalAlpha = f
        slab(c,81,327-(i+f)*9,33,7*f,"#ffb987",i+1>=blocks ? "#ffa064" : "#fa7049",
             Qt.rgba(0.92,0.28+i*0.035,0.22,0.92))
    }
    c.globalAlpha = 1

    const points = []
    for (let i=0;i<gpu.length;++i) {
        const n = gpu.length-1-i
        const v = n || !i ? gpu[i] : gpu[i-1]*(1-t)+gpu[i]*t
        const u = n ? (n-1+t)*3.5 : 0
        points.push(233+u,330-u/2-v*0.14)
    }
    if (points.length) {
        if (points.length>2) path(c,points,"#62e9ff",null,1.6)
        glow(c,233,points[points.length-1],8,"#62e9ff",0.9)
    }
}
