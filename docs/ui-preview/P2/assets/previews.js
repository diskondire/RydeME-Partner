// Optional local provider. Use exact model-key strings, including the 0x prefix.
// Keep local game artwork outside version control.
const assets = {icons:{lock:[0],car:[64],camera:[128],left:[192],right:[256],check:[320]}}
const nativePics = window.nativePics ||= {}
function fallbackPreview(category) {
 const bike = category === 'Motorcycle'
 const tall = ['XL','Vans'].includes(category)
 const roof = tall ? 'L106 67 Q115 57 142 57 H358 Q381 58 392 77 L404 111' :
   'L143 86 Q161 66 198 66 H280 Q308 66 332 83 L381 112'
 const glass = tall ? 'M104 109 L122 71 H217 V109 Z M227 71 H313 V109 H227 Z M323 71 H370 L389 109 H323 Z' :
   'M134 111 L168 82 Q177 77 209 77 H227 V111 Z M237 77 H283 Q302 77 320 91 L354 111 Z'
 const body = bike ? '<path d="M116 161 L169 113 L236 114 L280 86 L335 99 L362 138 L275 166 L229 165 L191 131 Z M284 83 L316 57 L343 60 L322 90" fill="#d9c9e0"/><path d="M306 80 L377 164 M252 160 L202 112 L123 92" stroke="#ff89b8" stroke-width="10" fill="none"/>' :
 '<path d="M35 169 L40 134 Q43 120 83 115 '+roof+' Q458 118 474 137 L479 167 L455 174 H63 Z" fill="#c6b6d0"/><path d="'+glass+'" fill="#251f31"/><path d="M48 146 H459" stroke="#907f9e" stroke-width="3"/><path d="M44 133 H78 M426 134 H465" stroke="#ff75ab" stroke-width="8"/>'
 const wheels = [123,377].map(x=>'<circle cx="'+x+'" cy="163" r="33" fill="#100d15" stroke="#4c4156" stroke-width="4"/><circle cx="'+x+'" cy="163" r="16" fill="#988aa7"/>').join('')
 return 'data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 256"><rect width="512" height="256" fill="#19141f"/><ellipse cx="256" cy="189" rx="226" ry="10" fill="#0b0910"/>'+body+wheels+'<text x="256" y="232" fill="#d5c9e0" text-anchor="middle" font-family="sans-serif" font-size="20">'+category+' · Illustration</text></svg>')
}
for (const v of fleet) nativePics[v.key] ||= fallbackPreview(v.category)
