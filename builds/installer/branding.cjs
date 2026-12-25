const fs=require("fs"), sharp=require("sharp");
const svg=fs.readFileSync("branding/MyLab.svg","utf8").trim();
const render=n=>sharp(Buffer.from(svg),{density:Math.ceil(n*72/440)}).resize(n).png().toBuffer();
(async()=>{
 fs.writeFileSync("branding/MyLab.png",await render(1024));
 const sizes=[16,20,24,32,40,48,64,96,128,256];
 const header=Buffer.alloc(6+16*sizes.length);
 header.writeUInt16LE(1,2);header.writeUInt16LE(sizes.length,4);
 const parts=[header];let off=header.length;
 for(const [i,n] of sizes.entries()){
  const buf=await render(n),p=6+16*i;
  header[p]=header[p+1]=n%256;
  header.writeUInt16LE(1,p+4);header.writeUInt16LE(32,p+6);
  header.writeUInt32LE(buf.length,p+8);header.writeUInt32LE(off,p+12);
  parts.push(buf);off+=buf.length;
 }
 fs.writeFileSync("branding/MyLab.ico",Buffer.concat(parts));
 const mark=svg.replace('width="440" height="440"','x="141" y="16" width="198" height="198"');
 const splash='<svg xmlns="http://www.w3.org/2000/svg" width="480" height="384">'+mark+
 '<g text-anchor="middle" font-family="Segoe UI" font-weight="700"><text x="240" y="299" font-size="82" fill="white">MyLab</text><text x="243" y="345" font-size="17" letter-spacing="5" fill="#78dafa">FPS AIM TRAINER</text></g></svg>';
 const png=await sharp(Buffer.from(splash),{density:216}).resize(480).png().toBuffer();
 fs.writeFileSync("branding/splash.png",png);
 await sharp(png).flatten({background:'#060d24'}).png().toFile('builds/V1.0/Preview.png');
})();
