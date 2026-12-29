# 畫 App 圖示。python3 gen.py <輸出.html>；每張是 412×412 的圓角方塊
import sys
def frame(k,inner,shot): return f'<div class="i" {shot}><div class="b"><svg viewBox="0 0 412 412" width="412" style="display:block">{inner}</svg></div></div>'
CSS='''<!DOCTYPE html><meta charset="utf-8"><style>
body{margin:0;background:transparent}.i{position:relative;width:512px;height:512px;overflow:hidden}
.b{position:absolute;left:50px;top:50px;width:412px;height:412px;border-radius:93px;overflow:hidden;box-shadow:0 4px 14px #0003,0 0 2px #0003}.w{display:flex;background:#a89c94}</style>'''

def jia(k,c1,c2,under1,under2,cat,eye,f1,f2,f3):
    """甲：一整張貼紙從右下角捲起來，貓在底下眨眼"""
    fold='M426 84C388 158 322 204 250 254C176 306 96 356 40 426'          # 捲邊最外緣
    flap='M426 84C388 118 342 120 296 110C254 101 222 112 213 148C202 196 164 230 124 272C82 316 56 370 40 426C96 356 176 306 250 254C322 204 388 158 426 84Z'
    return f'''<defs>
<linearGradient id="a{k}" x1="0" y1="0" x2=".7" y2="1"><stop stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></linearGradient>
<linearGradient id="u{k}" x1="0" y1="0" x2="1" y2="1"><stop stop-color="{under1}"/><stop offset="1" stop-color="{under2}"/></linearGradient>
<linearGradient id="f{k}" gradientUnits="userSpaceOnUse" x1="196" y1="132" x2="262" y2="258"><stop stop-color="{f1}"/><stop offset=".55" stop-color="{f2}"/><stop offset="1" stop-color="{f3}"/></linearGradient>
<clipPath id="top{k}"><path d="M-10 -10H426V84C388 158 322 204 250 254C176 306 96 356 40 426H-10Z"/></clipPath>
<clipPath id="bot{k}"><path d="{fold}H426Z"/></clipPath>
<filter id="b{k}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="15"/></filter><filter id="s{k}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="12"/></filter></defs>
<rect width="412" height="412" fill="url(#u{k})"/>
<g clip-path="url(#bot{k})">
 <path fill="{cat}" d="M152 236c0-27 31-38 50-20l33 31h72l33-31c19-18 50-7 50 20v86a88 88 0 0 1-88 88h-62a88 88 0 0 1-88-88z"/>
 <circle cx="232" cy="322" r="20" fill="{eye}"/><path d="M290 332c11-27 47-27 58 0" fill="none" stroke="{eye}" stroke-width="19" stroke-linecap="round"/>
 <path d="{fold}" transform="translate(9 14)" fill="none" stroke="#000" stroke-opacity=".5" stroke-width="30" filter="url(#b{k})"/>
</g>
<g clip-path="url(#top{k})"><rect width="412" height="412" fill="url(#a{k})"/><path d="{flap}" transform="translate(-7 -5)" fill="#5A1408" fill-opacity=".34" filter="url(#s{k})"/></g>
<path d="{flap}" fill="url(#f{k})"/>'''

HEAD='M44 106c0-48 55-67 88-36l38 36h72l38-36c33-31 88-12 88 36'
def yi(k,bg1,bg2,s1,s2,eye,f1,f2,f3):
    """乙：深色底上一張貓形貼紙，右下角自然捲起來，露出底下的小色塊"""
    body=HEAD+'V226C348 270 310 296 278 320C248 342 228 356 214 370H134A90 90 0 0 1 44 280Z'
    flap='M368 226C344 248 316 250 290 246C260 241 243 250 241 274C239 300 231 318 223 334C216 348 213 358 214 370C228 356 248 342 278 320C310 296 348 270 368 226Z'
    q=[(376,280,0,'#5BE0A8'),(334,322,1,'#FFC94D'),(378,326,0,'#FF5C6C'),(288,362,0,'#5BC8F5'),(334,366,0,'#FF8AB8')]
    dots=''.join(f'<circle cx="{x}" cy="{y}" r="14" fill="{c}"/>' if t else f'<rect x="{x-16}" y="{y-12}" width="32" height="24" rx="7.500" fill="{c}"/>' for x,y,t,c in q)
    return f'''<defs>
<linearGradient id="a{k}" x1=".2" y1="0" x2=".7" y2="1"><stop stop-color="{s1}"/><stop offset="1" stop-color="{s2}"/></linearGradient>
<linearGradient id="u{k}" x1="0" y1="0" x2="0" y2="1"><stop stop-color="{bg1}"/><stop offset="1" stop-color="{bg2}"/></linearGradient>
<linearGradient id="f{k}" gradientUnits="userSpaceOnUse" x1="246" y1="246" x2="288" y2="312"><stop stop-color="{f1}"/><stop offset=".55" stop-color="{f2}"/><stop offset="1" stop-color="{f3}"/></linearGradient>
<clipPath id="in{k}"><path d="{body}"/></clipPath>
<filter id="b{k}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="11"/></filter><filter id="s{k}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="8"/></filter></defs>
<rect width="412" height="412" fill="url(#u{k})"/>{dots}
<path d="{body}" transform="translate(4 11)" fill="#000" fill-opacity=".5" filter="url(#b{k})"/>
<path d="{body}" fill="url(#a{k})"/>
<g clip-path="url(#in{k})"><path d="{flap}" transform="translate(-5 -4)" fill="#3A1408" fill-opacity=".36" filter="url(#s{k})"/></g>
<circle cx="146" cy="196" r="26" fill="{eye}"/><path d="M216 208c13-33 57-33 70 0" fill="none" stroke="{eye}" stroke-width="25" stroke-linecap="round"/>
<path d="{flap}" fill="url(#f{k})"/>'''

J=[('#FF9470','#FA5F43','#333C5E','#1C2238','#FFF6EA','#232A45','#FFFDF9','#FFE6D6','#F0B79E'),
   ('#57D3BF','#1E9C93','#FFE3A3','#FFC659','#26333C','#FFD66E','#FFFFFF','#DDF4EE','#96CFC4')]
Y=[('#3A435E','#1D2233','#FF9470','#FA5F43','#FFF8EF','#FFFDF9','#FFE6D6','#F0B79E'),
   ('#3A435E','#1D2233','#FFF9F0','#F3E3CF','#2B3350','#FFFFFF','#FBEFE0','#D9BFA4')]
if __name__=='__main__':
    out,what=sys.argv[1],sys.argv[2]
    if what=='all': open(out,'w').write(CSS+'<div class="w" data-shot="all" style="width:2048px">'+''.join(frame(f'j{i}',jia(f'j{i}',*p),'') for i,p in enumerate(J))+''.join(frame(f'y{i}',yi(f'y{i}',*p),'') for i,p in enumerate(Y))+'</div>')
    else:
        f,n=(jia,J) if what[0]=='j' else (yi,Y); open(out,'w').write(CSS+frame('x',f('x',*n[int(what[1])]),'data-shot="icon"'))
