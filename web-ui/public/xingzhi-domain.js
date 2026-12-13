(function dartProgram(){function copyProperties(a,b){var t=Object.keys(a)
for(var s=0;s<t.length;s++){var r=t[s]
b[r]=a[r]}}function mixinPropertiesHard(a,b){var t=Object.keys(a)
for(var s=0;s<t.length;s++){var r=t[s]
if(!b.hasOwnProperty(r)){b[r]=a[r]}}}function mixinPropertiesEasy(a,b){Object.assign(b,a)}var z=function(){var t=function(){}
t.prototype={p:{}}
var s=new t()
if(!(Object.getPrototypeOf(s)&&Object.getPrototypeOf(s).p===t.prototype.p))return false
try{if(typeof navigator!="undefined"&&typeof navigator.userAgent=="string"&&navigator.userAgent.indexOf("Chrome/")>=0)return true
if(typeof version=="function"&&version.length==0){var r=version()
if(/^\d+\.\d+\.\d+\.\d+$/.test(r))return true}}catch(q){}return false}()
function inherit(a,b){a.prototype.constructor=a
a.prototype["$i"+a.name]=a
if(b!=null){if(z){Object.setPrototypeOf(a.prototype,b.prototype)
return}var t=Object.create(b.prototype)
copyProperties(a.prototype,t)
a.prototype=t}}function inheritMany(a,b){for(var t=0;t<b.length;t++){inherit(b[t],a)}}function mixinEasy(a,b){mixinPropertiesEasy(b.prototype,a.prototype)
a.prototype.constructor=a}function mixinHard(a,b){mixinPropertiesHard(b.prototype,a.prototype)
a.prototype.constructor=a}function lazy(a,b,c,d){var t=a
a[b]=t
a[c]=function(){if(a[b]===t){a[b]=d()}a[c]=function(){return this[b]}
return a[b]}}function lazyFinal(a,b,c,d){var t=a
a[b]=t
a[c]=function(){if(a[b]===t){var s=d()
if(a[b]!==t){A.pR(b)}a[b]=s}var r=a[b]
a[c]=function(){return r}
return r}}function makeConstList(a,b){if(b!=null)A.QI(a,b)
a.$flags=7
return a}function convertToFastObject(a){function t(){}t.prototype=a
new t()
return a}function convertAllToFastObject(a){for(var t=0;t<a.length;++t){convertToFastObject(a[t])}}var y=0
function instanceTearOffGetter(a,b){var t=null
return a?function(c){if(t===null)t=A.qm(b)
return new t(c,this)}:function(){if(t===null)t=A.qm(b)
return new t(this,null)}}function staticTearOffGetter(a){var t=null
return function(){if(t===null)t=A.qm(a).prototype
return t}}var x=0
function tearOffParameters(a,b,c,d,e,f,g,h,i,j){if(typeof h=="number"){h+=x}return{co:a,iS:b,iI:c,rC:d,dV:e,cs:f,fs:g,fT:h,aI:i||0,nDA:j}}function installStaticTearOff(a,b,c,d,e,f,g,h){var t=tearOffParameters(a,true,false,c,d,e,f,g,h,false)
var s=staticTearOffGetter(t)
a[b]=s}function installInstanceTearOff(a,b,c,d,e,f,g,h,i,j){c=!!c
var t=tearOffParameters(a,false,c,d,e,f,g,h,i,!!j)
var s=instanceTearOffGetter(c,t)
a[b]=s}function setOrUpdateInterceptorsByTag(a){var t=v.interceptorsByTag
if(!t){v.interceptorsByTag=a
return}copyProperties(a,t)}function setOrUpdateLeafTags(a){var t=v.leafTags
if(!t){v.leafTags=a
return}copyProperties(a,t)}function updateTypes(a){var t=v.types
var s=t.length
t.push.apply(t,a)
return s}function updateHolder(a,b){copyProperties(b,a)
return a}var hunkHelpers=function(){var t=function(a,b,c,d,e){return function(f,g,h,i){return installInstanceTearOff(f,g,a,b,c,d,[h],i,e,false)}},s=function(a,b,c,d){return function(e,f,g,h){return installStaticTearOff(e,f,a,b,c,[g],h,d)}}
return{inherit:inherit,inheritMany:inheritMany,mixin:mixinEasy,mixinHard:mixinHard,installStaticTearOff:installStaticTearOff,installInstanceTearOff:installInstanceTearOff,_instance_0u:t(0,0,null,["$0"],0),_instance_1u:t(0,1,null,["$1"],0),_instance_2u:t(0,2,null,["$2"],0),_instance_0i:t(1,0,null,["$0"],0),_instance_1i:t(1,1,null,["$1"],0),_instance_2i:t(1,2,null,["$2"],0),_static_0:s(0,null,["$0"],0),_static_1:s(1,null,["$1"],0),_static_2:s(2,null,["$2"],0),makeConstList:makeConstList,lazy:lazy,lazyFinal:lazyFinal,updateHolder:updateHolder,convertToFastObject:convertToFastObject,updateTypes:updateTypes,setOrUpdateInterceptorsByTag:setOrUpdateInterceptorsByTag,setOrUpdateLeafTags:setOrUpdateLeafTags}}()
function initializeDeferredHunk(a){x=v.types.length
a(hunkHelpers,v,w,$)}var J={
Qu(a,b,c,d){return{i:a,p:b,e:c,x:d}},
M3(a){var t,s,r,q,p,o="_$dart_js",n=a[v.dispatchPropertyName]
if(n==null)if($.K==null){A.M()
n=a[v.dispatchPropertyName]}if(n!=null){t=n.p
if(!1===t)return n.i
if(!0===t)return a
s=Object.getPrototypeOf(a)
if(t===s)return n.i
if(n.e===s)throw A.J(A.y("Return interceptor for "+A.E(t(a,n))))}r=a.constructor
if(r==null)q=null
else{p=$.z
if(p==null)p=$.z=A.m(o)
q=r[p]}if(q!=null)return q
q=A.w3(a)
if(q!=null)return q
if(typeof a=="function")return B.DG
t=Object.getPrototypeOf(a)
if(t==null)return B.ZQ
if(t===Object.prototype)return B.ZQ
if(typeof r=="function"){p=$.z
if(p==null)p=$.z=A.m(o)
Object.defineProperty(r,p,{value:B.vB,enumerable:false,writable:true,configurable:true})
return B.vB}return B.vB},
Qi(a,b){if(a<0||a>4294967295)throw A.J(A.TE(a,0,4294967295,"length",null))
return J.py(new Array(a),b)},
py(a,b){var t=A.QI(a,b.C("jd<0>"))
t.$flags=1
return t},
yZ(a,b){var t=u.U
return J.IM(t.a(a),t.a(b))},
Ga(a){if(a<256)switch(a){case 9:case 10:case 11:case 12:case 13:case 32:case 133:case 160:return!0
default:return!1}switch(a){case 5760:case 8192:case 8193:case 8194:case 8195:case 8196:case 8197:case 8198:case 8199:case 8200:case 8201:case 8202:case 8232:case 8233:case 8239:case 8287:case 12288:case 65279:return!0
default:return!1}},
mm(a,b){var t,s
for(t=a.length;b<t;){s=a.charCodeAt(b)
if(s!==32&&s!==13&&!J.Ga(s))break;++b}return b},
c1(a,b){var t,s,r
for(t=a.length;b>0;b=s){s=b-1
if(!(s<t))return A.n(a,s)
r=a.charCodeAt(s)
if(r!==32&&r!==13&&!J.Ga(r))break}return b},
Qc(a){if(typeof a=="number")return J.qI.prototype
if(typeof a=="string")return J.Dr.prototype
if(a==null)return a
if(!(a instanceof A.Mh))return J.kd.prototype
return a},
U6(a){if(typeof a=="string")return J.Dr.prototype
if(a==null)return a
if(Array.isArray(a))return J.jd.prototype
if(typeof a!="object"){if(typeof a=="function")return J.c5.prototype
if(typeof a=="symbol")return J.Dw.prototype
if(typeof a=="bigint")return J.yP.prototype
return a}if(a instanceof A.Mh)return a
return J.M3(a)},
Wx(a){if(typeof a=="number")return J.qI.prototype
if(a==null)return a
if(!(a instanceof A.Mh))return J.kd.prototype
return a},
ia(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.im.prototype
return J.kD.prototype}if(typeof a=="string")return J.Dr.prototype
if(a==null)return J.PE.prototype
if(typeof a=="boolean")return J.yE.prototype
if(Array.isArray(a))return J.jd.prototype
if(typeof a!="object"){if(typeof a=="function")return J.c5.prototype
if(typeof a=="symbol")return J.Dw.prototype
if(typeof a=="bigint")return J.yP.prototype
return a}if(a instanceof A.Mh)return a
return J.M3(a)},
id(a){if(typeof a=="number")return J.qI.prototype
if(typeof a=="string")return J.Dr.prototype
if(a==null)return a
if(Array.isArray(a))return J.jd.prototype
if(typeof a!="object"){if(typeof a=="function")return J.c5.prototype
if(typeof a=="symbol")return J.Dw.prototype
if(typeof a=="bigint")return J.yP.prototype
return a}if(a instanceof A.Mh)return a
return J.M3(a)},
w1(a){if(a==null)return a
if(Array.isArray(a))return J.jd.prototype
if(typeof a!="object"){if(typeof a=="function")return J.c5.prototype
if(typeof a=="symbol")return J.Dw.prototype
if(typeof a=="bigint")return J.yP.prototype
return a}if(a instanceof A.Mh)return a
return J.M3(a)},
A5(a,b){return J.w1(a).eR(a,b)},
El(a,b){return J.w1(a).dr(a,b)},
GA(a,b){return J.w1(a).F(a,b)},
H(a){return J.U6(a).gB(a)},
I(a){return J.w1(a).gkz(a)},
IM(a,b){return J.Qc(a).iM(a,b)},
LC(a){return J.w1(a).gJS(a)},
M1(a,b,c){return J.w1(a).E2(a,b,c)},
Na(a,b){if(typeof a=="number"&&typeof b=="number")return a>b
return J.Wx(a).os(a,b)},
Ns(a,b,c,d,e){return J.w1(a).YW(a,b,c,d,e)},
Nu(a){return J.ia(a).giO(a)},
RS(a){return J.w1(a).gM(a)},
Rh(a){return J.ia(a)["["](a)},
S4(a){return J.ia(a).gbx(a)},
Z3(a,b){return J.w1(a).ev(a,b)},
Zo(a,b){return J.w1(a).i(a,b)},
bb(a,b){if(typeof a=="number"&&typeof b=="number")return a+b
return J.id(a).Bz(a,b)},
cf(a,b){if(a==null)return b==null
if(typeof a!="object")return b!=null&&a===b
return J.ia(a).DN(a,b)},
kc(a,b){if(typeof a=="number"&&typeof b=="number")return a*b
return J.Qc(a).Ix(a,b)},
nK(a,b){return J.w1(a).Nk(a,b)},
u9(a,b,c){return J.w1(a).Y(a,b,c)},
uT(a,b){return J.w1(a).Vr(a,b)},
uU(a){return J.U6(a).gl0(a)},
x9(a,b){if(typeof b==="number")if(Array.isArray(a)||typeof a=="string"||A.wV(a,a[v.dispatchPropertyName]))if(b>>>0===b&&b<a.length)return a[b]
return J.U6(a).q(a,b)},
xp(a,b){return J.U6(a).sB(a,b)},
vB:function vB(){},
yE:function yE(){},
PE:function PE(){},
J5:function J5(){},
zh:function zh(){},
iC:function iC(){},
kd:function kd(){},
c5:function c5(){},
yP:function yP(){},
Dw:function Dw(){},
jd:function jd(a){this.$ti=a},
BC:function BC(){},
Po:function Po(a){this.$ti=a},
m1:function m1(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
qI:function qI(){},
im:function im(){},
kD:function kD(){},
Dr:function Dr(){}},A={FK:function FK(){},
GJ(a,b,c){if(u.Q.b(a))return new A.ol(a,b.C("@<0>").m(c).C("ol<1,2>"))
return new A.Zy(a,b.C("@<0>").m(c).C("Zy<1,2>"))},
G(a){return new A.SH("Field '"+a+"' has been assigned during initialization.")},
la(a){return new A.SH("Field '"+a+"' has not been initialized.")},
RI(a){return new A.SH("Field '"+a+"' has already been initialized.")},
yc(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
qL(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
ks(a){var t,s
for(t=$.xg.length,s=0;s<t;++s)if(a===$.xg[s])return!0
return!1},
j5(a,b,c,d){A.k1(b,"start")
if(c!=null){A.k1(c,"end")
if(b>c)A.v(A.TE(b,0,c,"start",null))}return new A.nH(a,b,c,d.C("nH<0>"))},
K1(a,b,c,d){if(u.Q.b(a))return new A.xy(a,b,c.C("@<0>").m(d).C("xy<1,2>"))
return new A.i1(a,b,c.C("@<0>").m(d).C("i1<1,2>"))},
bK(a,b,c){var t="count"
if(u.Q.b(a)){A.UI(b,t,u.S)
A.k1(b,t)
return new A.Zf(a,b,c.C("Zf<0>"))}A.UI(b,t,u.S)
A.k1(b,t)
return new A.AM(a,b,c.C("AM<0>"))},
Wp(){return new A.lj("No element")},
aD(){return new A.lj("Too few elements")},
BR:function BR(){},
Cf:function Cf(a,b){this.a=a
this.$ti=b},
Zy:function Zy(a,b){this.a=a
this.$ti=b},
ol:function ol(a,b){this.a=a
this.$ti=b},
Uq:function Uq(){},
B0:function B0(a,b){this.a=a
this.b=b},
jV:function jV(a,b){this.a=a
this.$ti=b},
SH:function SH(a){this.a=a},
zl:function zl(){},
bQ:function bQ(){},
aL:function aL(){},
nH:function nH(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.$ti=d},
a7:function a7(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
i1:function i1(a,b,c){this.a=a
this.b=b
this.$ti=c},
xy:function xy(a,b,c){this.a=a
this.b=b
this.$ti=c},
MH:function MH(a,b,c){var _=this
_.a=null
_.b=a
_.c=b
_.$ti=c},
A8:function A8(a,b,c){this.a=a
this.b=b
this.$ti=c},
oi:function oi(a,b,c){this.a=a
this.b=b
this.$ti=c},
SO:function SO(a,b,c){this.a=a
this.b=b
this.$ti=c},
AM:function AM(a,b,c){this.a=a
this.b=b
this.$ti=c},
Zf:function Zf(a,b,c){this.a=a
this.b=b
this.$ti=c},
U1:function U1(a,b,c){this.a=a
this.b=b
this.$ti=c},
MB:function MB(a){this.$ti=a},
Fu:function Fu(a){this.$ti=a},
SU:function SU(){},
iK:function iK(a,b){this.a=a
this.$ti=b},
QC:function QC(){},
Wz(){throw A.J(A.u0("Cannot modify constant Set"))},
NQ(a){var t=A.Jg(a)
if(t!=null)return t
return"minified:"+a},
wV(a,b){var t
if(b!=null){t=b.x
if(t!=null)return t}return u.p.b(a)},
E(a){var t
if(typeof a=="string")return a
if(typeof a=="number"){if(a!==0)return""+a}else if(!0===a)return"true"
else if(!1===a)return"false"
else if(a==null)return"null"
t=J.Rh(a)
return t},
eQ(a){var t,s=$.xu
if(s==null)s=$.xu=Symbol("identityHashCode")
t=a[s]
if(t==null){t=Math.random()*0x3fffffff|0
a[s]=t}return t},
Hp(a,b){var t,s=/^\s*[+-]?((0x[a-f0-9]+)|(\d+)|([a-z0-9]+))\s*$/i.exec(a)
if(s==null)return null
if(3>=s.length)return A.n(s,3)
t=s[3]
if(t!=null)return parseInt(a,10)
if(s[2]!=null)return parseInt(a,16)
return null},
lh(a){var t,s,r,q
if(a instanceof A.Mh)return A.d(A.zK(a),null)
t=J.ia(a)
if(t===B.Ok||t===B.Ub||u.o.b(a)){s=B.O4(a)
if(s!=="Object"&&s!=="")return s
r=a.constructor
if(typeof r=="function"){q=r.name
if(typeof q=="string"&&q!=="Object"&&q!=="")return q}}return A.d(A.zK(a),null)},
ik(a){var t,s,r
if(a==null||typeof a=="number"||A.rQ(a))return J.Rh(a)
if(typeof a=="string")return JSON.stringify(a)
if(a instanceof A.Tp)return a["["](0)
if(a instanceof A.S5)return a.k(!0)
t=$.Ve()
for(s=0;s<1;++s){r=t[s].R(a)
if(r!=null)return r}return"Instance of '"+A.lh(a)+"'"},
Lw(a){var t
if(a<=65535)return String.fromCharCode(a)
if(a<=1114111){t=a-65536
return String.fromCharCode((B.jn.A(t,10)|55296)>>>0,t&1023|56320)}throw A.J(A.TE(a,0,1114111,null,null))},
Nq(a,b,c,d,e,f,g,h,i){var t,s,r,q=b-1
if(0<=a&&a<100){a+=400
q-=4800}t=B.jn.zY(h,1000)
g+=B.jn.BU(h-t,1000)
s=i?Date.UTC(a,q,c,d,e,f,g):new Date(a,q,c,d,e,f,g).valueOf()
r=!0
if(!isNaN(s))if(!(s<-864e13))if(!(s>864e13))r=s===864e13&&t!==0
if(r)return null
return s},
o2(a){if(a.date===void 0)a.date=new Date(a.a)
return a.date},
tJ(a){return a.c?A.o2(a).getUTCFullYear()+0:A.o2(a).getFullYear()+0},
NS(a){return a.c?A.o2(a).getUTCMonth()+1:A.o2(a).getMonth()+1},
jA(a){return a.c?A.o2(a).getUTCDate()+0:A.o2(a).getDate()+0},
KL(a){return a.c?A.o2(a).getUTCHours()+0:A.o2(a).getHours()+0},
ch(a){return a.c?A.o2(a).getUTCMinutes()+0:A.o2(a).getMinutes()+0},
Jd(a){return a.c?A.o2(a).getUTCSeconds()+0:A.o2(a).getSeconds()+0},
Va(a){return a.c?A.o2(a).getUTCMilliseconds()+0:A.o2(a).getMilliseconds()+0},
Gh(a){return B.jn.zY((a.c?A.o2(a).getUTCDay()+0:A.o2(a).getDay()+0)+6,7)+1},
n(a,b){if(a==null)J.H(a)
throw A.J(A.j(a,b))},
j(a,b){var t,s="index"
if(!A.ok(b))return new A.AT(!0,b,s,null)
t=J.H(a)
if(b<0||b>=t)return A.xF(b,t,a,s)
return A.O7(b,s)},
au(a,b,c){if(a>c)return A.TE(a,0,c,"start",null)
if(b!=null)if(b<a||b>c)return A.TE(b,a,c,"end",null)
return new A.AT(!0,b,"end",null)},
tL(a){return new A.AT(!0,a,null,null)},
J(a){return A.r(a,new Error())},
r(a,b){var t
if(a==null)a=new A.Ez()
b.dartException=a
t=A.Ju
if("defineProperty" in Object){Object.defineProperty(b,"message",{get:t})
b.name=""}else b.toString=t
return b},
Ju(){return J.Rh(this.dartException)},
v(a,b){throw A.r(a,b==null?new Error():b)},
cW(a,b,c){var t
if(b==null)b=0
if(c==null)c=0
t=Error()
A.v(A.Bi(a,b,c),t)},
Bi(a,b,c){var t,s,r,q,p,o,n,m,l
if(typeof b=="string")t=b
else{s="[]=;add;removeWhere;retainWhere;removeRange;setRange;setInt8;setInt16;setInt32;setUint8;setUint16;setUint32;setFloat32;setFloat64".split(";")
r=s.length
q=b
if(q>r){c=q/r|0
q%=r}t=s[q]}p=typeof c=="string"?c:"modify;remove from;add to".split(";")[c]
o=u.j.b(a)?"list":"ByteData"
n=a.$flags|0
m="a "
if((n&4)!==0)l="constant "
else if((n&2)!==0){l="unmodifiable "
m="an "}else l=(n&1)!==0?"fixed-length ":""
return new A.ub("'"+t+"': Cannot "+p+" "+m+l+o)},
lk(a){throw A.J(A.a4(a))},
cM(a){var t,s,r,q,p,o
a=A.eA(a.replace(String({}),"$receiver$"))
t=a.match(/\\\$[a-zA-Z]+\\\$/g)
if(t==null)t=A.QI([],u.s)
s=t.indexOf("\\$arguments\\$")
r=t.indexOf("\\$argumentsExpr\\$")
q=t.indexOf("\\$expr\\$")
p=t.indexOf("\\$method\\$")
o=t.indexOf("\\$receiver\\$")
return new A.Zr(a.replace(new RegExp("\\\\\\$arguments\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$argumentsExpr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$expr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$method\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$receiver\\\\\\$","g"),"((?:x|[^x])*)"),s,r,q,p,o)},
S7(a){return function($expr$){var $argumentsExpr$="$arguments$"
try{$expr$.$method$($argumentsExpr$)}catch(t){return t.message}}(a)},
Mj(a){return function($expr$){try{$expr$.$method$}catch(t){return t.message}}(a)},
T3(a,b){var t=b==null,s=t?null:b.method
return new A.az(a,s,t?null:b.receiver)},
Ru(a){if(a==null)return new A.te(a)
if(typeof a!=="object")return a
if("dartException" in a)return A.tW(a,a.dartException)
return A.tl(a)},
tW(a,b){if(u.c.b(b))if(b.$thrownJsError==null)b.$thrownJsError=a
return b},
tl(a){var t,s,r,q,p,o,n,m,l,k,j,i,h
if(!("message" in a))return a
t=a.message
if("number" in a&&typeof a.number=="number"){s=a.number
r=s&65535
if((B.jn.A(s,16)&8191)===10)switch(r){case 438:return A.tW(a,A.T3(A.E(t)+" (Error "+r+")",null))
case 445:case 5007:A.E(t)
return A.tW(a,new A.W0())}}if(a instanceof TypeError){q=$.Sn()
p=$.lq()
o=$.N9()
n=$.iI()
m=$.UN()
l=$.Zh()
k=$.cP()
$.c3()
j=$.HK()
i=$.r1()
h=q.j(t)
if(h!=null)return A.tW(a,A.T3(A.B(t),h))
else{h=p.j(t)
if(h!=null){h.method="call"
return A.tW(a,A.T3(A.B(t),h))}else if(o.j(t)!=null||n.j(t)!=null||m.j(t)!=null||l.j(t)!=null||k.j(t)!=null||n.j(t)!=null||j.j(t)!=null||i.j(t)!=null){A.B(t)
return A.tW(a,new A.W0())}}return A.tW(a,new A.vV(typeof t=="string"?t:""))}if(a instanceof RangeError){if(typeof t=="string"&&t.indexOf("call stack")!==-1)return new A.VS()
t=function(b){try{return String(b)}catch(g){}return null}(a)
return A.tW(a,new A.AT(!1,null,null,typeof t=="string"?t.replace(/^RangeError:\s*/,""):t))}if(typeof InternalError=="function"&&a instanceof InternalError)if(typeof t=="string"&&t==="too much recursion")return new A.VS()
return a},
CU(a){if(a==null)return J.Nu(a)
if(typeof a=="object")return A.eQ(a)
return J.Nu(a)},
B7(a,b){var t,s,r,q=a.length
for(t=0;t<q;t=r){s=t+1
r=s+1
b.Y(0,a[t],a[s])}return b},
pp(a,b,c,d,e,f){u.Z.a(a)
switch(A.IZ(b)){case 0:return a.$0()
case 1:return a.$1(c)
case 2:return a.$2(c,d)
case 3:return a.$3(c,d,e)
case 4:return a.$4(c,d,e,f)}throw A.J(new A.CD("Unsupported number of arguments for wrapped closure"))},
tR(a,b){var t=a.$identity
if(!!t)return t
t=A.co(a,b)
a.$identity=t
return t},
co(a,b){var t
switch(b){case 0:t=a.$0
break
case 1:t=a.$1
break
case 2:t=a.$2
break
case 3:t=a.$3
break
case 4:t=a.$4
break
default:t=null}if(t!=null)return t.bind(a)
return function(c,d,e){return function(f,g,h,i){return e(c,d,f,g,h,i)}}(a,b,A.pp)},
iA(a1){var t,s,r,q,p,o,n,m,l,k,j=a1.co,i=a1.iS,h=a1.iI,g=a1.nDA,f=a1.aI,e=a1.fs,d=a1.cs,c=e[0],b=d[0],a=j[c],a0=a1.fT
a0.toString
t=i?Object.create(new A.zx().constructor.prototype):Object.create(new A.jy(null,null).constructor.prototype)
t.$initialize=t.constructor
s=i?function static_tear_off(){this.$initialize()}:function tear_off(a2,a3){this.$initialize(a2,a3)}
t.constructor=s
s.prototype=t
t.$_name=c
t.$_target=a
r=!i
if(r)q=A.bx(c,a,h,g)
else{t.$static_name=c
q=a}t.$S=A.fm(a0,i,h)
t[b]=q
for(p=q,o=1;o<e.length;++o){n=e[o]
if(typeof n=="string"){m=j[n]
l=n
n=m}else l=""
k=d[o]
if(k!=null){if(r)n=A.bx(l,n,h,g)
t[k]=n}if(o===f)p=n}t.$C=p
t.$R=a1.rC
t.$D=a1.dV
return s},
fm(a,b,c){if(typeof a=="number")return a
if(typeof a=="string"){if(b)throw A.J("Cannot compute signature for static tearoff.")
return function(d,e){return function(){return e(this,d)}}(a,A.Tn)}throw A.J("Error in functionType of tearoff")},
vq(a,b,c,d){var t=A.yS
switch(b?-1:a){case 0:return function(e,f){return function(){return f(this)[e]()}}(c,t)
case 1:return function(e,f){return function(g){return f(this)[e](g)}}(c,t)
case 2:return function(e,f){return function(g,h){return f(this)[e](g,h)}}(c,t)
case 3:return function(e,f){return function(g,h,i){return f(this)[e](g,h,i)}}(c,t)
case 4:return function(e,f){return function(g,h,i,j){return f(this)[e](g,h,i,j)}}(c,t)
case 5:return function(e,f){return function(g,h,i,j,k){return f(this)[e](g,h,i,j,k)}}(c,t)
default:return function(e,f){return function(){return e.apply(f(this),arguments)}}(d,t)}},
bx(a,b,c,d){if(c)return A.Hf(a,b,d)
return A.vq(b.length,d,a,b)},
Z4(a,b,c,d){var t=A.yS,s=A.AO
switch(b?-1:a){case 0:throw A.J(new A.Eq("Intercepted function with no arguments."))
case 1:return function(e,f,g){return function(){return f(this)[e](g(this))}}(c,s,t)
case 2:return function(e,f,g){return function(h){return f(this)[e](g(this),h)}}(c,s,t)
case 3:return function(e,f,g){return function(h,i){return f(this)[e](g(this),h,i)}}(c,s,t)
case 4:return function(e,f,g){return function(h,i,j){return f(this)[e](g(this),h,i,j)}}(c,s,t)
case 5:return function(e,f,g){return function(h,i,j,k){return f(this)[e](g(this),h,i,j,k)}}(c,s,t)
case 6:return function(e,f,g){return function(h,i,j,k,l){return f(this)[e](g(this),h,i,j,k,l)}}(c,s,t)
default:return function(e,f,g){return function(){var r=[g(this)]
Array.prototype.push.apply(r,arguments)
return e.apply(f(this),r)}}(d,s,t)}},
Hf(a,b,c){var t,s
if($.Hb==null)$.Hb=A.L4("interceptor")
if($.i0==null)$.i0=A.L4("receiver")
t=b.length
s=A.Z4(t,c,a,b)
return s},
qm(a){return A.iA(a)},
Tn(a,b){return A.cE(v.typeUniverse,A.zK(a.a),b)},
yS(a){return a.a},
AO(a){return a.b},
L4(a){var t,s,r,q=new A.jy("receiver","interceptor"),p=Object.getOwnPropertyNames(q)
p.$flags=1
t=p
for(p=t.length,s=0;s<p;++s){r=t[s]
if(q[r]===a)return r}throw A.J(A.q("Field name "+a+" not found."))},
m(a){return v.getIsolateTag(a)},
w3(a){var t,s,r,q,p,o=A.B($.a.$1(a)),n=$.x[o]
if(n!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:n,enumerable:false,writable:true,configurable:true})
return n.i}t=$.vv[o]
if(t!=null)return t
s=v.interceptorsByTag[o]
if(s==null){r=A.t($.u.$2(a,o))
if(r!=null){n=$.x[r]
if(n!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:n,enumerable:false,writable:true,configurable:true})
return n.i}t=$.vv[r]
if(t!=null)return t
s=v.interceptorsByTag[r]
o=r}}if(s==null)return null
t=s.prototype
q=o[0]
if(q==="!"){n=A.l(t)
$.x[o]=n
Object.defineProperty(a,v.dispatchPropertyName,{value:n,enumerable:false,writable:true,configurable:true})
return n.i}if(q==="~"){$.vv[o]=t
return t}if(q==="-"){p=A.l(t)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:p,enumerable:false,writable:true,configurable:true})
return p.i}if(q==="+")return A.k(a,t)
if(q==="*")throw A.J(A.y(o))
if(v.leafTags[o]===true){p=A.l(t)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:p,enumerable:false,writable:true,configurable:true})
return p.i}else return A.k(a,t)},
k(a,b){var t=Object.getPrototypeOf(a)
Object.defineProperty(t,v.dispatchPropertyName,{value:J.Qu(b,t,null,null),enumerable:false,writable:true,configurable:true})
return b},
l(a){return J.Qu(a,!1,null,!!a.$iXj)},
VF(a,b,c){var t=b.prototype
if(v.leafTags[a]===true)return A.l(t)
else return J.Qu(t,c,null,null)},
M(){if(!0===$.K)return
$.K=!0
A.Z1()},
Z1(){var t,s,r,q,p,o,n,m
$.x=Object.create(null)
$.vv=Object.create(null)
A.kO()
t=v.interceptorsByTag
s=Object.getOwnPropertyNames(t)
if(typeof window!="undefined"){window
r=function(){}
for(q=0;q<s.length;++q){p=s[q]
o=$.x7.$1(p)
if(o!=null){n=A.VF(p,t[p],o)
if(n!=null){Object.defineProperty(o,v.dispatchPropertyName,{value:n,enumerable:false,writable:true,configurable:true})
r.prototype=o}}}}for(q=0;q<s.length;++q){p=s[q]
if(/^[A-Za-z_]/.test(p)){m=t[p]
t["!"+p]=m
t["~"+p]=m
t["-"+p]=m
t["+"+p]=m
t["*"+p]=m}}},
kO(){var t,s,r,q,p,o,n=B.Yq()
n=A.ud(B.KU,A.ud(B.fQ,A.ud(B.i7,A.ud(B.i7,A.ud(B.xi,A.ud(B.dk,A.ud(B.wb(B.O4),n)))))))
if(typeof dartNativeDispatchHooksTransformer!="undefined"){t=dartNativeDispatchHooksTransformer
if(typeof t=="function")t=[t]
if(Array.isArray(t))for(s=0;s<t.length;++s){r=t[s]
if(typeof r=="function")n=r(n)||n}}q=n.getTag
p=n.getUnknownTag
o=n.prototypeForTag
$.a=new A.dC(q)
$.u=new A.wN(p)
$.x7=new A.VX(o)},
ud(a,b){return a(b)||b},
Wk(a,b){var t=b.length,s=v.rttc[""+t+";"+a]
if(s==null)return null
if(t===0)return s
if(t===s.length)return s.apply(null,b)
return s(b)},
v4(a,b,c,d,e,f){var t=b?"m":"",s=c?"":"i",r=d?"u":"",q=e?"s":"",p=function(g,h){try{return new RegExp(g,h)}catch(o){return o}}(a,t+s+r+q+f)
if(p instanceof RegExp)return p
throw A.J(A.cD("Illegal RegExp pattern ("+String(p)+")",a))},
m2(a,b,c){var t=a.indexOf(b,c)
return t>=0},
A4(a){if(a.indexOf("$",0)>=0)return a.replace(/\$/g,"$$$$")
return a},
Ke(a,b,c,d){var t=b.UZ(a,d)
if(t==null)return a
return A.wC(a,t.b.index,t.geX(),c)},
eA(a){if(/[[\]{}()*+?.\\^$|]/.test(a))return a.replace(/[[\]{}()*+?.\\^$|]/g,"\\$&")
return a},
ys(a,b,c){var t=A.nM(a,b,c)
return t},
nM(a,b,c){var t,s,r
if(b===""){if(a==="")return c
t=a.length
for(s=c,r=0;r<t;++r)s=s+a[r]+c
return s.charCodeAt(0)==0?s:s}if(a.indexOf(b,0)<0)return a
if(a.length<500||c.indexOf("$",0)>=0)return a.split(b).join(c)
return a.replace(new RegExp(A.eA(b),"g"),A.A4(c))},
bR(a,b,c,d){return d===0?a.replace(b.b,A.A4(c)):A.Ke(a,b,c,d)},
wC(a,b,c,d){return a.substring(0,b)+d+a.substring(c)},
mG:function mG(a,b){this.a=a
this.b=b},
hJ:function hJ(a,b,c){this.a=a
this.b=b
this.c=c},
vI:function vI(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
hh:function hh(){},
XX:function XX(a,b,c){this.a=a
this.b=b
this.$ti=c},
rY:function rY(){},
Zr:function Zr(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
W0:function W0(){},
az:function az(a,b,c){this.a=a
this.b=b
this.c=c},
vV:function vV(a){this.a=a},
te:function te(a){this.a=a},
Tp:function Tp(){},
Ay:function Ay(){},
E1:function E1(){},
lc:function lc(){},
zx:function zx(){},
jy:function jy(a,b){this.a=a
this.b=b},
Eq:function Eq(a){this.a=a},
N5:function N5(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
ew:function ew(a){this.a=a},
vh:function vh(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=null},
Gp:function Gp(a,b){this.a=a
this.$ti=b},
N6:function N6(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
C5:function C5(a,b){this.a=a
this.$ti=b},
HQ:function HQ(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
dC:function dC(a){this.a=a},
wN:function wN(a){this.a=a},
VX:function VX(a){this.a=a},
S5:function S5(){},
P0:function P0(){},
w4:function w4(){},
VR:function VR(a,b){var _=this
_.a=a
_.b=b
_.e=_.d=_.c=null},
EK:function EK(a){this.b=a},
Pb:function Pb(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
od(a,b,c){if(a>>>0!==a||a>=c)throw A.J(A.j(b,a))},
rM(a,b,c){var t
if(!(a>>>0!==a))t=b>>>0!==b||a>b||b>c
else t=!0
if(t)throw A.J(A.au(a,b,c))
return b},
eH:function eH(){},
b0:function b0(){},
DV:function DV(){},
V6:function V6(){},
WB:function WB(){},
ZG:function ZG(){},
xZ(a,b){var t=b.c
return t==null?b.c=A.Q2(a,"b8",[b.x]):t},
Q1(a){var t=a.w
if(t===6||t===7)return A.Q1(a.x)
return t===11||t===12},
mD(a){return a.as},
q7(a){return A.Ew(v.typeUniverse,a,!1)},
PL(a0,a1,a2,a3){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=a1.w
switch(a){case 5:case 1:case 2:case 3:case 4:return a1
case 6:t=a1.x
s=A.PL(a0,t,a2,a3)
if(s===t)return a1
return A.Bc(a0,s,!0)
case 7:t=a1.x
s=A.PL(a0,t,a2,a3)
if(s===t)return a1
return A.LN(a0,s,!0)
case 8:r=a1.y
q=A.bZ(a0,r,a2,a3)
if(q===r)return a1
return A.Q2(a0,a1.x,q)
case 9:p=a1.x
o=A.PL(a0,p,a2,a3)
n=a1.y
m=A.bZ(a0,n,a2,a3)
if(o===p&&m===n)return a1
return A.ap(a0,o,m)
case 10:l=a1.x
k=a1.y
j=A.bZ(a0,k,a2,a3)
if(j===k)return a1
return A.oP(a0,l,j)
case 11:i=a1.x
h=A.PL(a0,i,a2,a3)
g=a1.y
f=A.qT(a0,g,a2,a3)
if(h===i&&f===g)return a1
return A.Nf(a0,h,f)
case 12:e=a1.y
a3+=e.length
d=A.bZ(a0,e,a2,a3)
p=a1.x
o=A.PL(a0,p,a2,a3)
if(d===e&&o===p)return a1
return A.DS(a0,o,d,!0)
case 13:c=a1.x
if(c<a3)return a1
b=a2[c-a3]
if(b==null)return a1
return b
default:throw A.J(A.hV("Attempted to substitute unexpected RTI kind "+a))}},
bZ(a,b,c,d){var t,s,r,q,p=b.length,o=A.vU(p)
for(t=!1,s=0;s<p;++s){r=b[s]
q=A.PL(a,r,c,d)
if(q!==r)t=!0
o[s]=q}return t?o:b},
vO(a,b,c,d){var t,s,r,q,p,o,n=b.length,m=A.vU(n)
for(t=!1,s=0;s<n;s+=3){r=b[s]
q=b[s+1]
p=b[s+2]
o=A.PL(a,p,c,d)
if(o!==p)t=!0
m.splice(s,3,r,q,o)}return t?m:b},
qT(a,b,c,d){var t,s=b.a,r=A.bZ(a,s,c,d),q=b.b,p=A.bZ(a,q,c,d),o=b.c,n=A.vO(a,o,c,d)
if(r===s&&p===q&&n===o)return b
t=new A.ET()
t.a=r
t.b=p
t.c=n
return t},
QI(a,b){a[v.arrayRti]=b
return a},
JS(a){var t=a.$S
if(t!=null){if(typeof t=="number")return A.Bp(t)
return a.$S()}return null},
Ue(a,b){var t
if(A.Q1(b))if(a instanceof A.Tp){t=A.JS(a)
if(t!=null)return t}return A.zK(a)},
zK(a){if(a instanceof A.Mh)return A.Lh(a)
if(Array.isArray(a))return A.t6(a)
return A.VU(J.ia(a))},
t6(a){var t=a[v.arrayRti],s=u.b
if(t==null)return s
if(t.constructor!==s.constructor)return s
return t},
Lh(a){var t=a.$ti
return t!=null?t:A.VU(a)},
VU(a){var t=a.constructor,s=t.$ccache
if(s!=null)return s
return A.r9(a,t)},
r9(a,b){var t=a instanceof A.Tp?Object.getPrototypeOf(Object.getPrototypeOf(a)).constructor:b,s=A.ai(v.typeUniverse,t.name)
b.$ccache=s
return s},
Bp(a){var t,s=v.types,r=s[a]
if(typeof r=="string"){t=A.Ew(v.typeUniverse,r,!1)
s[a]=t
return t}return r},
RW(a){return A.Kx(A.Lh(a))},
A(a){var t
if(a instanceof A.S5)return A.Mi(a.$r,a.n())
t=a instanceof A.Tp?A.JS(a):null
if(t!=null)return t
if(u.bW.b(a))return J.S4(a).a
if(Array.isArray(a))return A.t6(a)
return A.zK(a)},
Kx(a){var t=a.r
return t==null?a.r=new A.lY(a):t},
Mi(a,b){var t,s,r=b,q=r.length
if(q===0)return u.cD
if(0>=q)return A.n(r,0)
t=A.cE(v.typeUniverse,A.A(r[0]),"@<0>")
for(s=1;s<q;++s){if(!(s<r.length))return A.n(r,s)
t=A.v5(v.typeUniverse,t,A.A(r[s]))}return A.cE(v.typeUniverse,t,a)},
xq(a){return A.Kx(A.Ew(v.typeUniverse,a,!1))},
JJ(a){var t=this
t.b=A.fr(t)
return t.b(a)},
fr(a){var t,s,r,q,p
if(a===u.K)return A.ke
if(A.cc(a))return A.Iw
t=a.w
if(t===6)return A.AQ
if(t===1)return A.JY
if(t===7)return A.fg
s=A.U5(a)
if(s!=null)return s
if(t===8){r=a.x
if(a.y.every(A.cc)){a.f="$i"+r
if(r==="zM")return A.yM
if(a===u.m)return A.xD
return A.t4}}else if(t===10){q=A.Wk(a.x,a.y)
p=q==null?A.JY:q
return p==null?A.Ti(p):p}return A.YO},
U5(a){if(a.w===8){if(a===u.S)return A.ok
if(a===u.V||a===u.H)return A.KH
if(a===u.N)return A.MM
if(a===u.y)return A.rQ}return null},
Au(a){var t=this,s=A.Oz
if(A.cc(t))s=A.hn
else if(t===u.K)s=A.Ti
else if(A.lR(t)){s=A.l4
if(t===u.I)s=A.Uc
else if(t===u.u)s=A.t
else if(t===u.cG)s=A.M4
else if(t===u.ae)s=A.cU
else if(t===u.dd)s=A.Qk
else if(t===u.aQ)s=A.wI}else if(t===u.S)s=A.IZ
else if(t===u.N)s=A.B
else if(t===u.y)s=A.p8
else if(t===u.H)s=A.z5
else if(t===u.V)s=A.rV
else if(t===u.m)s=A.AN
t.a=s
return t.a(a)},
YO(a){var t=this
if(a==null)return A.lR(t)
return A.t1(v.typeUniverse,A.Ue(a,t),t)},
AQ(a){if(a==null)return!0
return this.x.b(a)},
t4(a){var t,s=this
if(a==null)return A.lR(s)
t=s.f
if(a instanceof A.Mh)return!!a[t]
return!!J.ia(a)[t]},
yM(a){var t,s=this
if(a==null)return A.lR(s)
if(typeof a!="object")return!1
if(Array.isArray(a))return!0
t=s.f
if(a instanceof A.Mh)return!!a[t]
return!!J.ia(a)[t]},
xD(a){var t=this
if(a==null)return!1
if(typeof a=="object"){if(a instanceof A.Mh)return!!a[t.f]
return!0}if(typeof a=="function")return!0
return!1},
Vl(a){if(typeof a=="object"){if(a instanceof A.Mh)return u.m.b(a)
return!0}if(typeof a=="function")return!0
return!1},
Oz(a){var t=this
if(a==null){if(A.lR(t))return a}else if(t.b(a))return a
throw A.r(A.fT(a,t),new Error())},
l4(a){var t=this
if(a==null||t.b(a))return a
throw A.r(A.fT(a,t),new Error())},
fT(a,b){return new A.i("TypeError: "+A.p(a,A.d(b,null)))},
p(a,b){return A.h(a)+": type '"+A.d(A.A(a),null)+"' is not a subtype of type '"+b+"'"},
L(a,b){return new A.i("TypeError: "+A.p(a,b))},
fg(a){var t=this
return t.x.b(a)||A.xZ(v.typeUniverse,t).b(a)},
ke(a){return a!=null},
Ti(a){if(a!=null)return a
throw A.r(A.L(a,"Object"),new Error())},
Iw(a){return!0},
hn(a){return a},
JY(a){return!1},
rQ(a){return!0===a||!1===a},
p8(a){if(!0===a)return!0
if(!1===a)return!1
throw A.r(A.L(a,"bool"),new Error())},
M4(a){if(!0===a)return!0
if(!1===a)return!1
if(a==null)return a
throw A.r(A.L(a,"bool?"),new Error())},
rV(a){if(typeof a=="number")return a
throw A.r(A.L(a,"double"),new Error())},
Qk(a){if(typeof a=="number")return a
if(a==null)return a
throw A.r(A.L(a,"double?"),new Error())},
ok(a){return typeof a=="number"&&Math.floor(a)===a},
IZ(a){if(typeof a=="number"&&Math.floor(a)===a)return a
throw A.r(A.L(a,"int"),new Error())},
Uc(a){if(typeof a=="number"&&Math.floor(a)===a)return a
if(a==null)return a
throw A.r(A.L(a,"int?"),new Error())},
KH(a){return typeof a=="number"},
z5(a){if(typeof a=="number")return a
throw A.r(A.L(a,"num"),new Error())},
cU(a){if(typeof a=="number")return a
if(a==null)return a
throw A.r(A.L(a,"num?"),new Error())},
MM(a){return typeof a=="string"},
B(a){if(typeof a=="string")return a
throw A.r(A.L(a,"String"),new Error())},
t(a){if(typeof a=="string")return a
if(a==null)return a
throw A.r(A.L(a,"String?"),new Error())},
AN(a){if(A.Vl(a))return a
throw A.r(A.L(a,"JSObject"),new Error())},
wI(a){if(a==null)return a
if(A.Vl(a))return a
throw A.r(A.L(a,"JSObject?"),new Error())},
c(a,b){var t,s,r
for(t="",s="",r=0;r<a.length;++r,s=", ")t+=s+A.d(a[r],b)
return t},
w(a,b){var t,s,r,q,p,o,n=a.x,m=a.y
if(""===n)return"("+A.c(m,b)+")"
t=m.length
s=n.split(",")
r=s.length-t
for(q="(",p="",o=0;o<t;++o,p=", "){q+=p
if(r===0)q+="{"
q+=A.d(m[o],b)
if(r>=0)q+=" "+s[r];++r}return q+"})"},
b(a2,a3,a4){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=", ",a1=null
if(a4!=null){t=a4.length
if(a3==null)a3=A.QI([],u.s)
else a1=a3.length
s=a3.length
for(r=t;r>0;--r)B.Nm.i(a3,"T"+(s+r))
for(q=u.X,p="<",o="",r=0;r<t;++r,o=a0){n=a3.length
m=n-1-r
if(!(m>=0))return A.n(a3,m)
p=p+o+a3[m]
l=a4[r]
k=l.w
if(!(k===2||k===3||k===4||k===5||l===q))p+=" extends "+A.d(l,a3)}p+=">"}else p=""
q=a2.x
j=a2.y
i=j.a
h=i.length
g=j.b
f=g.length
e=j.c
d=e.length
c=A.d(q,a3)
for(b="",a="",r=0;r<h;++r,a=a0)b+=a+A.d(i[r],a3)
if(f>0){b+=a+"["
for(a="",r=0;r<f;++r,a=a0)b+=a+A.d(g[r],a3)
b+="]"}if(d>0){b+=a+"{"
for(a="",r=0;r<d;r+=3,a=a0){b+=a
if(e[r+1])b+="required "
b+=A.d(e[r+2],a3)+" "+e[r]}b+="}"}if(a1!=null){a3.toString
a3.length=a1}return p+"("+b+") => "+c},
d(a,b){var t,s,r,q,p,o,n,m=a.w
if(m===5)return"erased"
if(m===2)return"dynamic"
if(m===3)return"void"
if(m===1)return"Never"
if(m===4)return"any"
if(m===6){t=a.x
s=A.d(t,b)
r=t.w
return(r===11||r===12?"("+s+")":s)+"?"}if(m===7)return"FutureOr<"+A.d(a.x,b)+">"
if(m===8){q=A.o(a.x)
p=a.y
return p.length>0?q+("<"+A.c(p,b)+">"):q}if(m===10)return A.w(a,b)
if(m===11)return A.b(a,b,null)
if(m===12)return A.b(a.x,b,a.y)
if(m===13){o=a.x
n=b.length
o=n-1-o
if(!(o>=0&&o<n))return A.n(b,o)
return b[o]}return"?"},
o(a){var t=A.Jg(a)
if(t!=null)return t
return"minified:"+a},
Qo(a,b){var t=a.tR[b]
while(typeof t=="string")t=a.tR[t]
return t},
ai(a,b){var t,s,r,q,p,o=a.eT,n=o[b]
if(n==null)return A.Ew(a,b,!1)
else if(typeof n=="number"){t=n
s=A.mZ(a,5,"#")
r=A.vU(t)
for(q=0;q<t;++q)r[q]=s
p=A.Q2(a,b,r)
o[b]=p
return p}else return n},
xb(a,b){return A.Ix(a.tR,b)},
FF(a,b){return A.Ix(a.eT,b)},
Ew(a,b,c){var t,s=a.eC,r=s.get(b)
if(r!=null)return r
t=A.z1(a,null,b,!1)
s.set(b,t)
return t},
cE(a,b,c){var t,s,r=b.z
if(r==null)r=b.z=new Map()
t=r.get(c)
if(t!=null)return t
s=A.z1(a,b,c,!0)
r.set(c,s)
return s},
v5(a,b,c){var t,s,r,q=b.Q
if(q==null)q=b.Q=new Map()
t=c.as
s=q.get(t)
if(s!=null)return s
r=A.ap(a,b,c.w===9?c.y:[c])
q.set(t,r)
return r},
z1(a,b,c,d){return A.eT(A.ow(a,b,c,d))},
BD(a,b){b.a=A.Au
b.b=A.JJ
return b},
mZ(a,b,c){var t,s,r=a.eC.get(c)
if(r!=null)return r
t=new A.Jc(null,null)
t.w=b
t.as=c
s=A.BD(a,t)
a.eC.set(c,s)
return s},
Bc(a,b,c){var t,s=b.as+"?",r=a.eC.get(s)
if(r!=null)return r
t=A.ll(a,b,s,c)
a.eC.set(s,t)
return t},
ll(a,b,c,d){var t,s,r
if(d){t=b.w
s=!0
if(!A.cc(b))if(!(b===u.a||b===u.T))if(t!==6)s=t===7&&A.lR(b.x)
if(s)return b
else if(t===1)return u.a}r=new A.Jc(null,null)
r.w=6
r.x=b
r.as=c
return A.BD(a,r)},
LN(a,b,c){var t,s=b.as+"/",r=a.eC.get(s)
if(r!=null)return r
t=A.eV(a,b,s,c)
a.eC.set(s,t)
return t},
eV(a,b,c,d){var t,s
if(d){t=b.w
if(A.cc(b)||b===u.K)return b
else if(t===1)return A.Q2(a,"b8",[b])
else if(b===u.a||b===u.T)return u.bc}s=new A.Jc(null,null)
s.w=7
s.x=b
s.as=c
return A.BD(a,s)},
Hc(a,b){var t,s,r=""+b+"^",q=a.eC.get(r)
if(q!=null)return q
t=new A.Jc(null,null)
t.w=13
t.x=b
t.as=r
s=A.BD(a,t)
a.eC.set(r,s)
return s},
Ux(a){var t,s,r,q=a.length
for(t="",s="",r=0;r<q;++r,s=",")t+=s+a[r].as
return t},
CR(a){var t,s,r,q,p,o=a.length
for(t="",s="",r=0;r<o;r+=3,s=","){q=a[r]
p=a[r+1]?"!":":"
t+=s+q+p+a[r+2].as}return t},
Q2(a,b,c){var t,s,r,q=b
if(c.length>0)q+="<"+A.Ux(c)+">"
t=a.eC.get(q)
if(t!=null)return t
s=new A.Jc(null,null)
s.w=8
s.x=b
s.y=c
if(c.length>0)s.c=c[0]
s.as=q
r=A.BD(a,s)
a.eC.set(q,r)
return r},
ap(a,b,c){var t,s,r,q,p,o
if(b.w===9){t=b.x
s=b.y.concat(c)}else{s=c
t=b}r=t.as+(";<"+A.Ux(s)+">")
q=a.eC.get(r)
if(q!=null)return q
p=new A.Jc(null,null)
p.w=9
p.x=t
p.y=s
p.as=r
o=A.BD(a,p)
a.eC.set(r,o)
return o},
oP(a,b,c){var t,s,r="+"+(b+"("+A.Ux(c)+")"),q=a.eC.get(r)
if(q!=null)return q
t=new A.Jc(null,null)
t.w=10
t.x=b
t.y=c
t.as=r
s=A.BD(a,t)
a.eC.set(r,s)
return s},
Nf(a,b,c){var t,s,r,q,p,o=b.as,n=c.a,m=n.length,l=c.b,k=l.length,j=c.c,i=j.length,h="("+A.Ux(n)
if(k>0){t=m>0?",":""
h+=t+"["+A.Ux(l)+"]"}if(i>0){t=m>0?",":""
h+=t+"{"+A.CR(j)+"}"}s=o+(h+")")
r=a.eC.get(s)
if(r!=null)return r
q=new A.Jc(null,null)
q.w=11
q.x=b
q.y=c
q.as=s
p=A.BD(a,q)
a.eC.set(s,p)
return p},
DS(a,b,c,d){var t,s=b.as+("<"+A.Ux(c)+">"),r=a.eC.get(s)
if(r!=null)return r
t=A.hw(a,b,c,s,d)
a.eC.set(s,t)
return t},
hw(a,b,c,d,e){var t,s,r,q,p,o,n,m
if(e){t=c.length
s=A.vU(t)
for(r=0,q=0;q<t;++q){p=c[q]
if(p.w===1){s[q]=p;++r}}if(r>0){o=A.PL(a,b,s,0)
n=A.bZ(a,c,s,0)
return A.DS(a,o,n,c!==n)}}m=new A.Jc(null,null)
m.w=12
m.x=b
m.y=c
m.as=d
return A.BD(a,m)},
ow(a,b,c,d){return{u:a,e:b,r:c,s:[],p:0,n:d}},
eT(a){var t,s,r,q,p,o,n,m=a.r,l=a.s
for(t=m.length,s=0;s<t;){r=m.charCodeAt(s)
if(r>=48&&r<=57)s=A.Al(s+1,r,m,l)
else if((((r|32)>>>0)-97&65535)<26||r===95||r===36||r===124)s=A.R8(a,s,m,l,!1)
else if(r===46)s=A.R8(a,s,m,l,!0)
else{++s
switch(r){case 44:break
case 58:l.push(!1)
break
case 33:l.push(!0)
break
case 59:l.push(A.KQ(a.u,a.e,l.pop()))
break
case 94:l.push(A.Hc(a.u,l.pop()))
break
case 35:l.push(A.mZ(a.u,5,"#"))
break
case 64:l.push(A.mZ(a.u,2,"@"))
break
case 126:l.push(A.mZ(a.u,3,"~"))
break
case 60:l.push(a.p)
a.p=l.length
break
case 62:A.rD(a,l)
break
case 38:A.I3(a,l)
break
case 63:q=a.u
l.push(A.Bc(q,A.KQ(q,a.e,l.pop()),a.n))
break
case 47:q=a.u
l.push(A.LN(q,A.KQ(q,a.e,l.pop()),a.n))
break
case 40:l.push(-3)
l.push(a.p)
a.p=l.length
break
case 41:A.Mt(a,l)
break
case 91:l.push(a.p)
a.p=l.length
break
case 93:p=l.splice(a.p)
A.rT(a.u,a.e,p)
a.p=l.pop()
l.push(p)
l.push(-1)
break
case 123:l.push(a.p)
a.p=l.length
break
case 125:p=l.splice(a.p)
A.Be(a.u,a.e,p)
a.p=l.pop()
l.push(p)
l.push(-2)
break
case 43:o=m.indexOf("(",s)
l.push(m.substring(s,o))
l.push(-4)
l.push(a.p)
a.p=l.length
s=o+1
break
default:throw"Bad character "+r}}}n=l.pop()
return A.KQ(a.u,a.e,n)},
Al(a,b,c,d){var t,s,r=b-48
for(t=c.length;a<t;++a){s=c.charCodeAt(a)
if(!(s>=48&&s<=57))break
r=r*10+(s-48)}d.push(r)
return a},
R8(a,b,c,d,e){var t,s,r,q,p,o,n=b+1
for(t=c.length;n<t;++n){s=c.charCodeAt(n)
if(s===46){if(e)break
e=!0}else{if(!((((s|32)>>>0)-97&65535)<26||s===95||s===36||s===124))r=s>=48&&s<=57
else r=!0
if(!r)break}}q=c.substring(b,n)
if(e){t=a.u
p=a.e
if(p.w===9)p=p.x
o=A.Qo(t,p.x)[q]
if(o==null)A.v('No "'+q+'" in "'+A.mD(p)+'"')
d.push(A.cE(t,p,o))}else d.push(q)
return n},
rD(a,b){var t,s=a.u,r=A.oU(a,b),q=b.pop()
if(typeof q=="string")b.push(A.Q2(s,q,r))
else{t=A.KQ(s,a.e,q)
switch(t.w){case 11:b.push(A.DS(s,t,r,a.n))
break
default:b.push(A.ap(s,t,r))
break}}},
Mt(a,b){var t,s,r,q=a.u,p=b.pop(),o=null,n=null
if(typeof p=="number")switch(p){case-1:o=b.pop()
break
case-2:n=b.pop()
break
default:b.push(p)
break}else b.push(p)
t=A.oU(a,b)
p=b.pop()
switch(p){case-3:p=b.pop()
if(o==null)o=q.sEA
if(n==null)n=q.sEA
s=A.KQ(q,a.e,p)
r=new A.ET()
r.a=t
r.b=o
r.c=n
b.push(A.Nf(q,s,r))
return
case-4:b.push(A.oP(q,b.pop(),t))
return
default:throw A.J(A.hV("Unexpected state under `()`: "+A.E(p)))}},
I3(a,b){var t=b.pop()
if(0===t){b.push(A.mZ(a.u,1,"0&"))
return}if(1===t){b.push(A.mZ(a.u,4,"1&"))
return}throw A.J(A.hV("Unexpected extended operation "+A.E(t)))},
oU(a,b){var t=b.splice(a.p)
A.rT(a.u,a.e,t)
a.p=b.pop()
return t},
KQ(a,b,c){if(typeof c=="string")return A.Q2(a,c,a.sEA)
else if(typeof c=="number"){b.toString
return A.TV(a,b,c)}else return c},
rT(a,b,c){var t,s=c.length
for(t=0;t<s;++t)c[t]=A.KQ(a,b,c[t])},
Be(a,b,c){var t,s=c.length
for(t=2;t<s;t+=3)c[t]=A.KQ(a,b,c[t])},
TV(a,b,c){var t,s,r=b.w
if(r===9){if(c===0)return b.x
t=b.y
s=t.length
if(c<=s)return t[c-1]
c-=s
b=b.x
r=b.w}else if(c===0)return b
if(r!==8)throw A.J(A.hV("Indexed base must be an interface type"))
t=b.y
if(c<=t.length)return t[c-1]
throw A.J(A.hV("Bad index "+c+" for "+b["["](0)))},
t1(a,b,c){var t,s=b.d
if(s==null)s=b.d=new Map()
t=s.get(c)
if(t==null){t=A.We(a,b,null,c,null)
s.set(c,t)}return t},
We(a,b,c,d,e){var t,s,r,q,p,o,n,m,l,k,j
if(b===d)return!0
if(A.cc(d))return!0
t=b.w
if(t===4)return!0
if(A.cc(b))return!1
if(b.w===1)return!0
s=t===13
if(s)if(A.We(a,c[b.x],c,d,e))return!0
r=d.w
q=u.a
if(b===q||b===u.T){if(r===7)return A.We(a,b,c,d.x,e)
return d===q||d===u.T||r===6}if(d===u.K){if(t===7)return A.We(a,b.x,c,d,e)
return t!==6}if(t===7){if(!A.We(a,b.x,c,d,e))return!1
return A.We(a,A.xZ(a,b),c,d,e)}if(t===6)return A.We(a,q,c,d,e)&&A.We(a,b.x,c,d,e)
if(r===7){if(A.We(a,b,c,d.x,e))return!0
return A.We(a,b,c,A.xZ(a,d),e)}if(r===6)return A.We(a,b,c,q,e)||A.We(a,b,c,d.x,e)
if(s)return!1
q=t!==11
if((!q||t===12)&&d===u.Z)return!0
p=t===10
if(p&&d===u.cY)return!0
if(r===12){if(b===u.L)return!0
if(t!==12)return!1
o=b.y
n=d.y
m=o.length
if(m!==n.length)return!1
c=c==null?o:o.concat(c)
e=e==null?n:n.concat(e)
for(l=0;l<m;++l){k=o[l]
j=n[l]
if(!A.We(a,k,c,j,e)||!A.We(a,j,e,k,c))return!1}return A.bO(a,b.x,c,d.x,e)}if(r===11){if(b===u.L)return!0
if(q)return!1
return A.bO(a,b,c,d,e)}if(t===8){if(r!==8)return!1
return A.pG(a,b,c,d,e)}if(p&&r===10)return A.b6(a,b,c,d,e)
return!1},
bO(a2,a3,a4,a5,a6){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1
if(!A.We(a2,a3.x,a4,a5.x,a6))return!1
t=a3.y
s=a5.y
r=t.a
q=s.a
p=r.length
o=q.length
if(p>o)return!1
n=o-p
m=t.b
l=s.b
k=m.length
j=l.length
if(p+k<o+j)return!1
for(i=0;i<p;++i){h=r[i]
if(!A.We(a2,q[i],a6,h,a4))return!1}for(i=0;i<n;++i){h=m[i]
if(!A.We(a2,q[p+i],a6,h,a4))return!1}for(i=0;i<j;++i){h=m[n+i]
if(!A.We(a2,l[i],a6,h,a4))return!1}g=t.c
f=s.c
e=g.length
d=f.length
for(c=0,b=0;b<d;b+=3){a=f[b]
for(;;){if(c>=e)return!1
a0=g[c]
c+=3
if(a<a0)return!1
a1=g[c-2]
if(a0<a){if(a1)return!1
continue}h=f[b+1]
if(a1&&!h)return!1
h=g[c-1]
if(!A.We(a2,f[b+2],a6,h,a4))return!1
break}}while(c<e){if(g[c+1])return!1
c+=3}return!0},
pG(a,b,c,d,e){var t,s,r,q,p,o=b.x,n=d.x
while(o!==n){t=a.tR[o]
if(t==null)return!1
if(typeof t=="string"){o=t
continue}s=t[n]
if(s==null)return!1
r=s.length
q=r>0?new Array(r):v.typeUniverse.sEA
for(p=0;p<r;++p)q[p]=A.cE(a,b,s[p])
return A.SW(a,q,null,c,d.y,e)}return A.SW(a,b.y,null,c,d.y,e)},
SW(a,b,c,d,e,f){var t,s=b.length
for(t=0;t<s;++t)if(!A.We(a,b[t],d,e[t],f))return!1
return!0},
b6(a,b,c,d,e){var t,s=b.y,r=d.y,q=s.length
if(q!==r.length)return!1
if(b.x!==d.x)return!1
for(t=0;t<q;++t)if(!A.We(a,s[t],c,r[t],e))return!1
return!0},
lR(a){var t=a.w,s=!0
if(!(a===u.a||a===u.T))if(!A.cc(a))if(t!==6)s=t===7&&A.lR(a.x)
return s},
cc(a){var t=a.w
return t===2||t===3||t===4||t===5||a===u.X},
Ix(a,b){var t,s,r=Object.keys(b),q=r.length
for(t=0;t<q;++t){s=r[t]
a[s]=b[s]}},
vU(a){return a>0?new Array(a):v.typeUniverse.sEA},
Jc:function Jc(a,b){var _=this
_.a=a
_.b=b
_.r=_.f=_.d=_.c=null
_.w=0
_.as=_.Q=_.z=_.y=_.x=null},
ET:function ET(){this.c=this.b=this.a=null},
lY:function lY(a){this.a=a},
kS:function kS(){},
i:function i(a){this.a=a},
y7(a,b,c){return 0},
GV:function GV(a,b){var _=this
_.a=a
_.e=_.d=_.c=_.b=null
_.$ti=b},
q4:function q4(a,b){this.a=a
this.$ti=b},
L5(a,b){return new A.N5(a.C("@<0>").m(b).C("N5<1,2>"))},
EF(a,b,c){return b.C("@<0>").m(c).C("Fo<1,2>").a(A.B7(a,new A.N5(b.C("@<0>").m(c).C("N5<1,2>"))))},
Fl(a,b){return new A.N5(a.C("@<0>").m(b).C("N5<1,2>"))},
Ls(a){return new A.D0(a.C("D0<0>"))},
r2(a){return new A.D0(a.C("D0<0>"))},
T2(){var t=Object.create(null)
t["<non-identifier-key>"]=t
delete t["<non-identifier-key>"]
return t},
qC(a,b,c){var t=A.L5(b,c)
t.FV(0,a)
return t},
tM(a,b){var t,s,r=A.Ls(b)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.lk)(a),++s)r.i(0,b.a(a[s]))
return r},
Qv(a,b){var t=A.Ls(b)
t.FV(0,a)
return t},
nO(a){var t,s
if(A.ks(a))return"{...}"
t=new A.f("")
try{s={}
B.Nm.i($.xg,a)
t.a+="{"
s.a=!0
a.L(0,new A.ra(s,t))
t.a+="}"}finally{if(0>=$.xg.length)return A.n($.xg,-1)
$.xg.pop()}s=t.a
return s.charCodeAt(0)==0?s:s},
D0:function D0(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
bn:function bn(a){this.a=a
this.b=null},
GE:function GE(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
ar:function ar(){},
il:function il(){},
UB:function UB(a){this.a=a},
mb:function mb(a){this.a=a},
ra:function ra(a,b){this.a=a
this.b=b},
Vj:function Vj(){},
Xv:function Xv(){},
BS(a,b){var t,s,r,q=null
try{q=JSON.parse(a)}catch(s){t=A.Ru(s)
r=A.cD(String(t),null)
throw A.J(r)}r=A.Qe(q)
return r},
Qe(a){var t
if(a==null)return null
if(typeof a!="object")return a
if(!Array.isArray(a))return new A.uw(a,Object.create(null))
for(t=0;t<a.length;++t)a[t]=A.Qe(a[t])
return a},
Gy(a,b,c){return new A.Ud(a,b)},
tp(a){return a.P()},
Ug(a,b){return new A.Gs(a,[],A.Cy())},
uX(a,b,c){var t,s=new A.f(""),r=A.Ug(s,b)
r.J(a)
t=s.a
return t.charCodeAt(0)==0?t:t},
uw:function uw(a,b){this.a=a
this.b=b
this.c=null},
E5:function E5(a){this.a=a},
i8:function i8(a){this.a=a},
Uk:function Uk(){},
zF:function zF(){},
Ud:function Ud(a,b){this.a=a
this.b=b},
K8:function K8(a,b){this.a=a
this.b=b},
by:function by(){},
oj:function oj(a){this.b=a},
Mx:function Mx(a){this.a=a},
Sh:function Sh(){},
ti:function ti(a,b){this.a=a
this.b=b},
Gs:function Gs(a,b,c){this.c=a
this.a=b
this.b=c},
E3:function E3(){},
Rw:function Rw(a){this.b=0
this.c=a},
QA(a){var t=A.Hp(a,null)
if(t!=null)return t
throw A.J(A.cD(a,null))},
O8(a,b,c,d){var t,s=J.Qi(a,d)
if(a!==0&&b!=null)for(t=0;t<a;++t)s[t]=b
return s},
PW(a,b,c){var t,s=A.QI([],c.C("jd<0>"))
for(t=J.I(a);t.G();)B.Nm.i(s,c.a(t.gl()))
if(b)return s
s.$flags=1
return s},
ev(a,b){var t,s
if(Array.isArray(a))return A.QI(a.slice(0),b.C("jd<0>"))
t=A.QI([],b.C("jd<0>"))
for(s=J.I(a);s.G();)B.Nm.i(t,s.gl())
return t},
nu(a){return new A.VR(a,A.v4(a,!1,!0,!1,!1,""))},
vg(a,b,c){var t=J.I(b)
if(!t.G())return a
if(c.length===0){do a+=A.E(t.gl())
while(t.G())}else{a+=A.E(t.gl())
while(t.G())a=a+c+A.E(t.gl())}return a},
q1(a,b,c,d,e,f,g,h,i){var t=A.Nq(a,b,c,d,e,f,g,h,i)
if(t==null)return null
return new A.iP(A.tG(t,h,i),h,i)},
Gg(a,b,c){var t=A.Nq(a,b,c,0,0,0,0,0,!1)
return new A.iP(t==null?new A.D4(a,b,c,0,0,0,0,0).$0():t,0,!1)},
h8(a,b,c){var t=A.Nq(a,b,c,0,0,0,0,0,!0)
return new A.iP(t==null?new A.D4(a,b,c,0,0,0,0,0).$0():t,0,!0)},
Gl(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=$.pN().ej(a)
if(d!=null){t=new A.MF()
s=d.b
if(1>=s.length)return A.n(s,1)
r=s[1]
r.toString
q=A.QA(r)
if(2>=s.length)return A.n(s,2)
r=s[2]
r.toString
p=A.QA(r)
if(3>=s.length)return A.n(s,3)
r=s[3]
r.toString
o=A.QA(r)
if(4>=s.length)return A.n(s,4)
n=t.$1(s[4])
if(5>=s.length)return A.n(s,5)
m=t.$1(s[5])
if(6>=s.length)return A.n(s,6)
l=t.$1(s[6])
if(7>=s.length)return A.n(s,7)
k=new A.ZE().$1(s[7])
j=B.jn.BU(k,1000)
r=s.length
if(8>=r)return A.n(s,8)
i=s[8]!=null
if(i){if(9>=r)return A.n(s,9)
h=s[9]
if(h!=null){g=h==="-"?-1:1
if(10>=r)return A.n(s,10)
r=s[10]
r.toString
f=A.QA(r)
if(11>=s.length)return A.n(s,11)
m-=g*(t.$1(s[11])+60*f)}}e=A.q1(q,p,o,n,m,l,j,k%1000,i)
if(e==null)throw A.J(A.cD("Time out of range",a))
return e}else throw A.J(A.cD("Invalid date format",a))},
Ta(a){var t,s
try{t=A.Gl(a)
return t}catch(s){if(A.Ru(s) instanceof A.aE)return null
else throw s}},
tG(a,b,c){var t="microsecond"
if(b>999)throw A.J(A.TE(b,0,999,t,null))
if(a<-864e13||a>864e13)throw A.J(A.TE(a,-864e13,864e13,"millisecondsSinceEpoch",null))
if(a===864e13&&b!==0)throw A.J(A.L3(b,t,"Time including microseconds is outside valid range"))
return a},
Gq(a){var t=Math.abs(a),s=a<0?"-":""
if(t>=1000)return""+a
if(t>=100)return s+"0"+t
if(t>=10)return s+"00"+t
return s+"000"+t},
Ll(a){var t=Math.abs(a),s=a<0?"-":"+"
if(t>=1e5)return s+t
return s+"0"+t},
Vx(a){if(a>=100)return""+a
if(a>=10)return"0"+a
return"00"+a},
h0(a){if(a>=10)return""+a
return"0"+a},
kw(a,b,c){var t,s,r
for(t=a.length,s=0;s<t;++s){r=a[s]
if(r.b===b)return r}throw A.J(A.L3(b,"name","No enum value with that name"))},
h(a){if(typeof a=="number"||A.rQ(a)||a==null)return J.Rh(a)
if(typeof a=="string")return JSON.stringify(a)
return A.ik(a)},
hV(a){return new A.C6(a)},
q(a){return new A.AT(!1,null,null,a)},
L3(a,b,c){return new A.AT(!0,a,b,c)},
UI(a,b,c){return a},
O7(a,b){return new A.bJ(null,null,!0,a,b,"Value not in range")},
TE(a,b,c,d,e){return new A.bJ(b,c,!0,a,d,"Invalid value")},
jB(a,b,c){if(0>a||a>c)throw A.J(A.TE(a,0,c,"start",null))
if(b!=null){if(a>b||b>c)throw A.J(A.TE(b,a,c,"end",null))
return b}return c},
k1(a,b){if(a<0)throw A.J(A.TE(a,0,null,b,null))
return a},
xF(a,b,c,d){return new A.eY(b,!0,a,d,"Index out of range")},
u0(a){return new A.ub(a)},
y(a){return new A.D(a)},
PV(a){return new A.lj(a)},
a4(a){return new A.UV(a)},
cD(a,b){return new A.aE(a,b)},
Sd(a,b,c){var t,s
if(A.ks(a)){if(b==="("&&c===")")return"(...)"
return b+"..."+c}t=A.QI([],u.s)
B.Nm.i($.xg,a)
try{A.Vr(a,t)}finally{if(0>=$.xg.length)return A.n($.xg,-1)
$.xg.pop()}s=A.vg(b,u.R.a(t),", ")+c
return s.charCodeAt(0)==0?s:s},
tA(a,b,c){var t,s
if(A.ks(a))return b+"..."+c
t=new A.f(b)
B.Nm.i($.xg,a)
try{s=t
s.a=A.vg(s.a,a,", ")}finally{if(0>=$.xg.length)return A.n($.xg,-1)
$.xg.pop()}t.a+=c
s=t.a
return s.charCodeAt(0)==0?s:s},
Vr(a,b){var t,s,r,q,p,o,n,m=a.gkz(a),l=0,k=0
for(;;){if(!(l<80||k<3))break
if(!m.G())return
t=A.E(m.gl())
B.Nm.i(b,t)
l+=t.length+2;++k}if(!m.G()){if(k<=5)return
if(0>=b.length)return A.n(b,-1)
s=b.pop()
if(0>=b.length)return A.n(b,-1)
r=b.pop()}else{q=m.gl();++k
if(!m.G()){if(k<=4){B.Nm.i(b,A.E(q))
return}s=A.E(q)
if(0>=b.length)return A.n(b,-1)
r=b.pop()
l+=s.length+2}else{p=m.gl();++k
for(;m.G();q=p,p=o){o=m.gl();++k
if(k>100){for(;;){if(!(l>75&&k>3))break
if(0>=b.length)return A.n(b,-1)
l-=b.pop().length+2;--k}B.Nm.i(b,"...")
return}}r=A.E(q)
s=A.E(p)
l+=s.length+r.length+4}}if(k>b.length+2){l+=5
n="..."}else n=null
for(;;){if(!(l>80&&b.length>3))break
if(0>=b.length)return A.n(b,-1)
l-=b.pop().length+2
if(n==null){l+=5
n="..."}}if(n!=null)B.Nm.i(b,n)
B.Nm.i(b,r)
B.Nm.i(b,s)},
f5(a,b,c,d){var t
if(B.zt===c){t=B.jn.giO(a)
b=J.Nu(b)
return A.qL(A.yc(A.yc($.t8(),t),b))}if(B.zt===d){t=B.jn.giO(a)
b=J.Nu(b)
c=J.Nu(c)
return A.qL(A.yc(A.yc(A.yc($.t8(),t),b),c))}t=B.jn.giO(a)
b=J.Nu(b)
c=J.Nu(c)
d=J.Nu(d)
d=A.qL(A.yc(A.yc(A.yc(A.yc($.t8(),t),b),c),d))
return d},
D4:function D4(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
iP:function iP(a,b,c){this.a=a
this.b=b
this.c=c},
MF:function MF(){},
ZE:function ZE(){},
ck:function ck(){},
Ge:function Ge(){},
C6:function C6(a){this.a=a},
Ez:function Ez(){},
AT:function AT(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
bJ:function bJ(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.a=c
_.b=d
_.c=e
_.d=f},
eY:function eY(a,b,c,d,e){var _=this
_.f=a
_.a=b
_.b=c
_.c=d
_.d=e},
ub:function ub(a){this.a=a},
D:function D(a){this.a=a},
lj:function lj(a){this.a=a},
UV:function UV(a){this.a=a},
k5:function k5(){},
VS:function VS(){},
CD:function CD(a){this.a=a},
aE:function aE(a,b){this.a=a
this.b=b},
cX:function cX(){},
N3:function N3(a,b,c){this.a=a
this.b=b
this.$ti=c},
c8:function c8(){},
Mh:function Mh(){},
f:function f(a){this.a=a},
zo(a0){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=u.N,b=u.z,a=A.Fl(c,b)
a.Y(0,"format","xingzhi")
a.Y(0,"version",1)
a.Y(0,"exportedAt",a0.e)
t=a0.f
if(t.a!==0){t=A.qC(t,c,b)
t.Y(0,"timer",null)
a.Y(0,"planner",t)}t=u.d
s=A.QI([],t)
for(r=a0.a,q=r.length,p=u.X,o=u.u,n=u.l,m=0;m<r.length;r.length===q||(0,A.lk)(r),++m){l=r[m]
k=A.Fl(c,p)
k.Y(0,"id",l.a)
k.Y(0,"name",l.b)
k.Y(0,"type",l.c.b)
k.Y(0,"period",l.d.b)
k.Y(0,"target",l.e)
k.Y(0,"colorToken",l.f)
k.Y(0,"thresholdMode",l.r.b)
k.Y(0,"fixedThreshold",l.w)
k.Y(0,"lastWarnedCycleKey",l.x)
k.Y(0,"weekdays",l.y)
k.Y(0,"archivedAt",l.z)
j=l.Q
if(j.length!==0){i=A.QI([],n)
for(h=j.length,g=0;g<j.length;j.length===h||(0,A.lk)(j),++g){f=j[g]
i.push(A.EF(["start",f.a,"end",f.b],c,o))}k.Y(0,"pausedPeriods",i)}k.Y(0,"sortOrder",l.as)
k.Y(0,"createdAt",l.at)
k.Y(0,"updatedAt",l.ax)
s.push(k)}a.Y(0,"habits",s)
s=A.QI([],t)
for(r=a0.b,q=r.length,m=0;m<r.length;r.length===q||(0,A.lk)(r),++m){e=r[m]
o=e.f
if(o==null){o=A.nv(e)
o=B.xB.YX(B.jn["["](A.tJ(o)),4,"0")+"-"+B.xB.YX(B.jn["["](A.NS(o)),2,"0")+"-"+B.xB.YX(B.jn["["](A.jA(o)),2,"0")}s.push(A.EF(["id",e.a,"habitId",e.b,"occurredAtEpochMillis",e.c,"cycleKey",e.d,"localDate",o,"note",e.e],c,p))}a.Y(0,"events",s)
t=A.QI([],t)
for(s=a0.c,r=s.length,m=0;m<s.length;s.length===r||(0,A.lk)(s),++m){d=s[m]
t.push(A.EF(["id",d.a,"habitId",d.b,"minuteOfDay",d.c,"enabled",d.d],c,p))}a.Y(0,"reminders",t)
t=a0.d
a.Y(0,"preferences",A.EF(["themeMode",t.a.b,"selectedTab",t.c.b,"lastQuoteShownDate",t.b],c,b))
return a},
EP(c8){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3=null,c4=2101,c5="archivedAt",c6="fixedThreshold",c7="lastQuoteShownDate"
if(!J.cf(c8.q(0,"format"),"xingzhi")||!J.cf(c8.q(0,"version"),1))throw A.J(B.Yd)
r=A.Hs(c8.q(0,"exportedAt"),0,A.Gg(c4,1,1).a)
q=u.S
p=A.r2(q)
o=A.QI([],u.n)
for(n=A.Tq(c8.q(0,"habits"),1e4),m=n.$ti,n=new A.a7(n,n.gB(0),m.C("a7<aL.E>")),l=u.E,k=u.x,j=u.i,i=u.P,h=u.j,g=u._,m=m.C("aL.E");n.G();){f=n.d
if(f==null)f=m.a(f)
e=f.q(0,"id")
if(!A.ok(e)||e<1||e>2147483647)A.v(B.zJ)
if(!p.i(0,e))throw A.J(B.Mb)
d=f.q(0,"weekdays")
if(h.b(d)){c=J.U6(d)
c=c.gl0(d)||c.gB(d)>7}else c=!0
if(c)throw A.J(B.dg)
c=J.M1(d,new A.y1(),q)
b=A.ev(c,c.$ti.C("aL.E"))
c=f.q(0,"colorToken")
if(typeof c=="string")a=c.length>30
else a=!0
if(a)A.v(B.Dj)
if(!B.Nm.tg(B.iq,c))throw A.J(B.MI)
a0=f.q(0,"lastWarnedCycleKey")
if(a0!=null)A.rF(a0)
a1=A.QI([],g)
a=f.q(0,"pausedPeriods")
if(a==null)a=[]
if(!h.b(a)||J.H(a)>1e5)A.v(B.PE)
a=J.M1(a,A.z9(),i)
a2=a.$ti
a=new A.a7(a,a.gB(0),a2.C("a7<aL.E>"))
a2=a2.C("aL.E")
while(a.G()){a3=a.d
if(a3==null)a3=a2.a(a3)
a4=A.nb(a3.q(0,"start"))
a5=a3.q(0,"end")==null?c3:A.nb(a3.q(0,"end"))
a3=a5==null
if(!a3){if(a4===a5)a6=0
else a6=a4<a5?-1:1
a6=a6>=0}else a6=!1
a7=!0
if(!a6)if(!(a1.length!==0&&B.Nm.grZ(a1).b==null))a3=a3&&f.q(0,c5)==null
else a3=a7
else a3=a7
if(a3)throw A.J(B.f7)
B.Nm.i(a1,new A.th(a4,a5))}a=f.q(0,"name")
a2=!0
if(typeof a=="string")if(a.length<=40)a2=B.xB.bS(a).length===0
if(a2)A.v(B.Dj)
a2=A.y0(B.eo,f.q(0,"type"),k)
a3=A.y0(B.Os,f.q(0,"period"),j)
a6=f.q(0,"target")
if(!A.ok(a6)||a6<1||a6>999)A.v(B.zJ)
a7=A.y0(B.fJ,f.q(0,"thresholdMode"),l)
if(f.q(0,c6)==null)a8=c3
else{a8=f.q(0,c6)
if(!A.ok(a8)||a8<1||a8>999)A.v(B.zJ)}A.t(a0)
if(f.q(0,c5)==null)a9=c3
else{a9=f.q(0,c5)
b0=A.Gg(c4,1,1)
if(!A.ok(a9)||a9<0||a9>b0.a)A.v(B.zJ)}b0=f.q(0,"sortOrder")
if(!A.ok(b0)||b0<0||b0>2147483647)A.v(B.zJ)
b1=f.q(0,"createdAt")
b2=A.Gg(c4,1,1)
if(!A.ok(b1)||b1<0||b1>b2.a)A.v(B.zJ)
f=f.q(0,"updatedAt")
b2=A.Gg(c4,1,1)
if(!A.ok(f)||f<0||f>b2.a)A.v(B.zJ)
t=new A.ae(e,a,a2,a3,a6,c,a7,a8,a0,b,a9,a1,b0,b1,f)
try{A.Yg(t)}catch(b3){q=A.Ru(b3)
if(q instanceof A.AT){s=q
throw A.J(A.cD(J.Rh(s.d),c3))}else throw b3}if(t.ax>=t.at)if(t.z!=null){f=t.z
f.toString
f=f<t.at}else f=!1
else f=!0
if(f)throw A.J(B.fk)
B.Nm.i(o,t)}b4=A.r2(q)
b5=A.QI([],u.W)
for(n=A.Tq(c8.q(0,"events"),1e5),m=n.$ti,n=new A.a7(n,n.gB(0),m.C("a7<aL.E>")),m=m.C("aL.E");n.G();){l=n.d
if(l==null)l=m.a(l)
k=l.q(0,"id")
if(!A.ok(k)||k<1||k>2147483647)A.v(B.zJ)
if(!b4.i(0,k))throw A.J(B.Hd)
j=l.q(0,"habitId")
if(!A.ok(j)||j<1||j>2147483647)A.v(B.zJ)
if(!p.tg(0,j))throw A.J(B.r5)
b6=A.rF(l.q(0,"cycleKey"))
b7=A.nb(l.q(0,"localDate"))
if(b6==="once")b8=B.Nc
else if(B.xB.tg(b6,"-W"))b8=B.Hy
else{i=b6.length===7?B.aS:B.YI
b8=i}if(b8!==B.Nc&&A.SA(b8,A.Gl(b7))!==b6)throw A.J(B.xW)
i=l.q(0,"occurredAtEpochMillis")
h=A.Gg(c4,1,1)
if(!A.ok(i)||i<0||i>h.a)A.v(B.zJ)
l=l.q(0,"note")
if(typeof l=="string")h=l.length>500
else h=!0
if(h)A.v(B.Dj)
B.Nm.i(b5,new A.L2(k,j,i,b6,l,b7))}b9=A.r2(q)
c0=A.r2(u.N)
c1=A.QI([],u.w)
for(q=A.Tq(c8.q(0,"reminders"),5e4),n=q.$ti,q=new A.a7(q,q.gB(0),n.C("a7<aL.E>")),n=n.C("aL.E");q.G();){m=q.d
if(m==null)m=n.a(m)
l=m.q(0,"id")
if(!A.ok(l)||l<1||l>2147483647)A.v(B.zJ)
k=m.q(0,"habitId")
if(!A.ok(k)||k<1||k>2147483647)A.v(B.zJ)
j=m.q(0,"minuteOfDay")
if(!A.ok(j)||j<0||j>1439)A.v(B.zJ)
if(!b9.i(0,l)||!c0.i(0,A.E(k)+":"+A.E(j)))throw A.J(B.r7)
if(!p.tg(0,k))throw A.J(B.BM)
if(!A.rQ(m.q(0,"enabled")))throw A.J(B.Ig)
B.Nm.i(c1,new A.Md(l,k,j,A.p8(m.q(0,"enabled"))))}c2=A.zC(c8.q(0,"preferences"))
q=A.Li(c8.q(0,"planner"),p)
n=A.y0(B.xN,c2.q(0,"themeMode"),u.cJ)
m=A.y0(B.Yu,c2.q(0,"selectedTab"),u.e)
return new A.uC(o,b5,c1,new A.Tv(n,c2.q(0,c7)==null?c3:A.nb(c2.q(0,c7)),m),r,q)},
vb(a,b){var t,s,r,q,p,o,n,m,l,k,j,i,h=A.Fl(u.I,u.O)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.lk)(a),++s){r=a[s]
h.Y(0,r.a,r)}t=A.ev(b,u.F)
B.Nm.GT(t,new A.OT())
q=A.QI([["record_id","habit_id","habit_name","type","period","target","local_date","occurred_at_utc","cycle_key","note"]],u.D)
for(p=t.length,s=0;s<t.length;t.length===p||(0,A.lk)(t),++s){o=t[s]
n=o.b
if(h.NZ(n)){m=h.q(0,n).b
l=h.q(0,n).c
k=h.q(0,n).d
j=h.q(0,n).e
i=A.nv(o)
q.push([o.a,n,m,l.b,k.b,j,B.xB.YX(B.jn["["](A.tJ(i)),4,"0")+"-"+B.xB.YX(B.jn["["](A.NS(i)),2,"0")+"-"+B.xB.YX(B.jn["["](A.jA(i)),2,"0"),new A.iP(A.tG(o.c,0,!0),0,!0).qm(),o.d,o.e])}}return"\ufeff"+new A.A8(q,u.q.a(new A.Cg()),u.b3).zV(0,"\r\n")+"\r\n"},
Ab(a){var t,s=a==null?null:J.Rh(a)
if(s==null)s=""
if(typeof a=="string"){t=A.nu("^\\s*[=+\\-@]")
t=t.b.test(s)||B.xB.nC(s,"\t")||B.xB.nC(s,"\r")}else t=!1
if(t)s="'"+s
return'"'+A.ys(s,'"','""')+'"'},
zC(a){if(!u.P.b(a))throw A.J(B.tE)
return a},
Tq(a,b){if(!u.j.b(a)||J.H(a)>b)throw A.J(B.PE)
return J.M1(a,A.z9(),u.P)},
Hs(a,b,c){if(!A.ok(a)||a<b||a>c)throw A.J(B.zJ)
return a},
vF(a,b,c){var t=!0
if(typeof a=="string")if(a.length<=b)t=c&&B.xB.bS(a).length===0
if(t)throw A.J(B.Dj)
return a},
y0(a,b,c){var t,s,r
for(t=a.length,s=0;s<t;++s){r=a[s]
if(r.b===b)return r}throw A.J(B.x2)},
nb(a){var t,s
if(typeof a=="string"){t=A.nu("^\\d{4}-\\d{2}-\\d{2}$")
t=!t.b.test(a)}else t=!0
if(t)throw A.J(B.U6)
s=A.Ta(a)
if(s==null||A.tJ(s)<1900||A.tJ(s)>2100||A.DA(s)+"-"+B.xB.YX(B.jn["["](A.jA(s)),2,"0")!==a)throw A.J(B.U6)
return a},
rF(a){var t,s
if(J.cf(a,"once"))return"once"
if(typeof a!="string")throw A.J(B.ZD)
t=A.nu("^\\d{4}-\\d{2}-\\d{2}$")
if(t.b.test(a))return A.nb(a)
t=A.nu("^\\d{4}-\\d{2}$")
if(t.b.test(a)){A.nb(a+"-01")
return a}t=A.nu("^\\d{4}-W\\d{2}$")
if(t.b.test(a)){s=A.xf(B.Hy,a)
if(A.tJ(s)>=1900&&A.tJ(s)<=2100&&A.SA(B.Hy,s)===a)return a}throw A.J(B.ZD)},
eB(a){u.P.a(a)
if(!A.rQ(a.q(0,"pinned"))||!A.rQ(a.q(0,"remind")))throw A.J(B.DY)
return A.EF(["id",A.vF(a.q(0,"id"),120,!0),"title",B.xB.bS(A.vF(a.q(0,"title"),40,!0)),"date",A.nb(a.q(0,"date")),"pinned",a.q(0,"pinned"),"remind",a.q(0,"remind")],u.N,u.z)},
Or(a){var t,s,r,q=a.q(0,"mode")
if(!B.jk.tg(0,q))throw A.J(B.VG)
t=J.cf(q,"break")||a.q(0,"habitId")==null?null:A.Hs(a.q(0,"habitId"),1,2147483647)
s=A.vF(a.q(0,"id"),120,!0)
if(t==null)r=0
else{r=a.q(0,"goalMinutes")
r=A.Hs(r==null?0:r,0,1440)}return A.EF(["id",s,"mode",q,"habitId",t,"goalMinutes",r],u.N,u.z)},
Li(a4,a5){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b="recorded",a="localDate",a0="duration",a1="endsAt",a2=A.zC(a4==null?A.Fl(u.N,u.z):a4),a3=a2.q(0,"dates")
a3=A.Tq(a3==null?[]:a3,1e4)
t=a3.$ti
s=t.C("A8<aL.E,T8<qU,@>>")
r=A.ev(new A.A8(a3,t.C("T8<qU,@>(aL.E)").a(A.Kv()),s),s.C("aL.E"))
a3=A.t6(r)
if(new A.oi(r,a3.C("a2(1)").a(new A.fD()),a3.C("oi<1>")).gB(0)>1||new A.A8(r,a3.C("@(1)").a(new A.EN()),a3.C("A8<1,@>")).zH(0).a!==r.length)throw A.J(B.PL)
a3=u.N
q=A.r2(a3)
p=A.QI([],u.v)
t=a2.q(0,"sessions")
t=A.Tq(t==null?[]:t,1e5)
s=t.$ti
t=new A.a7(t,t.gB(0),s.C("a7<aL.E>"))
o=u.z
s=s.C("aL.E")
n=a5==null
m=!n
while(t.G()){l=t.d
if(l==null)l=s.a(l)
k=A.Or(l)
j=k.q(0,"habitId")
i=!0
if(q.i(0,A.B(k.q(0,"id"))))if(A.rQ(l.q(0,b)))i=j!=null&&m&&!a5.tg(0,j)
if(i)throw A.J(B.TT)
i=A.L5(a3,o)
i.FV(0,k)
h=l.q(0,"seconds")
if(!A.ok(h)||h<1||h>86400)A.v(B.zJ)
i.Y(0,"seconds",h)
h=l.q(0,"endedAt")
g=A.Gg(2101,1,1)
if(!A.ok(h)||h<0||h>g.a)A.v(B.zJ)
i.Y(0,"endedAt",h)
i.Y(0,a,A.nb(l.q(0,a)))
i.Y(0,b,l.q(0,b))
B.Nm.i(p,i)}if(n&&a2.q(0,"timer")!=null){t=r.length
s=p.length
if(t>1e4||s+1>1e5)A.v(B.Of)
f=A.zC(a2.q(0,"timer"))
e=A.Hs(f.q(0,a0),1,86400)
if(q.tg(0,f.q(0,"id")))throw A.J(B.S0)
t=A.qC(A.Or(f),a3,o)
t.Y(0,a0,e)
t.Y(0,a1,null)
if(f.q(0,a1)!=null)t.Y(0,a1,A.Hs(f.q(0,a1),0,A.Gg(2101,1,1).a-1))
else{d=A.Hs(f.q(0,"remainingMs"),1,e*1000)
t.FV(0,A.EF(["remainingMs",d,"remaining",B.jn.BU(d+999,1000)],a3,o))}c=t}else c=null
return A.EF(["dates",r,"sessions",p,"timer",c],a3,o)},
xi(a2,a3,a4){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b="sessions",a="id",a0=J.H(a2.q(0,"dates")),a1=a3.q(0,"dates")
a1=a1==null?null:J.H(a1)
if(a1==null)a1=0
t=J.H(a2.q(0,b))
s=a3.q(0,b)
s=s==null?null:J.H(s)
if(s==null)s=0
r=a2.q(0,"timer")==null?0:1
if(a0+a1>1e4||t+s+r>1e5)A.v(B.Of)
for(a0=["dates","sessions"],a1=u.R,t=u.G,s=u.N,r=u.z,q=u.j,p=0;p<2;++p){o=a0[p]
n=q.a(a2.q(0,o))
m=A.r2(r)
for(l=J.w1(n),k=l.gkz(n);k.G();)m.i(0,J.x9(k.gl(),a))
k=o==="sessions"
if(k){j=a2.q(0,"timer")
m.i(0,j==null?null:J.x9(j,a))}i=o==="dates"&&l.Vr(n,new A.m8())
j=a3.q(0,o)
j=J.I(a1.a(j==null?[]:j))
h=0
while(j.G()){g=j.gl()
f=J.x9(g,a)
while(!m.i(0,f)){++h
f="import-"+h}e=A.Fl(s,r)
for(t.a(g),d=g.gPu(),d=d.gkz(d);d.G();){c=d.gl()
e.Y(0,A.B(c.a),c.b)}e.Y(0,a,f)
if(i)e.Y(0,"pinned",!1)
if(k)e.Y(0,"habitId",a4.q(0,g.q(0,"habitId")))
l.i(n,e)}}},
Wj(a,b){var t,s,r,q,p=[]
if(a.q(0,"timer")!=null)p.push(a.q(0,"timer"))
B.Nm.FV(p,u.R.a(a.q(0,"sessions")))
t=p.length
s=0
for(;s<p.length;p.length===t||(0,A.lk)(p),++s){r=p[s]
q=J.U6(r)
if(J.cf(q.q(r,"habitId"),b)){q.Y(r,"habitId",null)
q.Y(r,"goalMinutes",0)}}},
jC(a,b,c){var t,s,r,q,p="duration",o="goalMinutes",n="localDate",m="recorded",l=u.j.a(a.q(0,"sessions")),k=new A.iP(A.tG(c,0,!1),0,!1),j=A.DA(k)+"-"+B.xB.YX(B.jn["["](A.jA(k)),2,"0"),i=b.q(0,"habitId"),h=A.IZ(b.q(0,p))
k=i!=null
if(k&&J.Na(b.q(0,o),0))for(t=J.LC(l),s=t.$ti,t=new A.a7(t,t.gB(0),s.C("a7<aL.E>")),s=s.C("aL.E");t.G();){r=t.d
if(r==null)r=s.a(r)
q=J.U6(r)
if(!J.cf(q.q(r,"habitId"),i)||!J.cf(q.q(r,n),j))continue
if(A.p8(q.q(r,m)))break
h+=A.IZ(q.q(r,"seconds"))}t=u.N
s=u.z
q=A.qC(A.Or(b),t,s)
q.Y(0,"seconds",b.q(0,p))
q.Y(0,"endedAt",c)
q.Y(0,n,j)
q.Y(0,m,!1)
J.Zo(l,q)
a.Y(0,"timer",null)
if(!k||h<A.z5(J.kc(b.q(0,o),60)))return null
return A.EF(["id",i,"date",j,"occurredAtEpochMillis",c],t,s)},
C7(a,a0,a1){var t,s,r,q,p,o,n,m,l=null,k="timer",j="sessions",i="duration",h="endsAt",g="remainingMs",f="remaining",e=a0.q(0,"op"),d=u.j,c=d.a(a.q(0,"dates")),b=J.ia(e)
if(b.DN(e,"saveDate")){t=A.eB(A.zC(a0.q(0,"item")))
d=J.w1(c)
s=d.aT(c,new A.qR(t))
b=s<0
if(b){r=d.gB(c)
if(r+1>1e4)A.v(B.Of)}if(A.p8(t.q(0,"pinned")))for(r=d.gkz(c);r.G();)J.u9(r.gl(),"pinned",!1)
if(b)d.i(c,t)
else d.Y(c,s,t)
return l}q=A.vF(a0.q(0,"id"),120,!0)
if(b.DN(e,"deleteDate")){J.nK(c,new A.KV(q))
return l}p=u.cO.a(a.q(0,k))
if(b.DN(e,"start")){b=p==null
if(J.cf(b?l:p.q(0,"id"),q)||J.uT(d.a(a.q(0,j)),new A.Ip(q)))return l
if(!b)throw A.J(A.PV("\u8bf7\u5148\u7ed3\u675f\u5f53\u524d\u8ba1\u65f6"))
d=J.H(c)
b=J.H(a.q(0,j))
if(d>1e4||b+1>1e5)A.v(B.Of)
o=A.Hs(a0.q(0,"seconds"),1,86400)
d=A.qC(A.Or(a0),u.N,u.z)
d.Y(0,i,o)
d.Y(0,h,A.Hs(a1+o*1000,0,A.Gg(2101,1,1).a-1))
a.Y(0,k,d)
return l}if(!B.HL.tg(0,e))throw A.J(B.Sk)
if(p==null||!J.cf(p.q(0,"id"),q))return l
n=A.Uc(p.q(0,h))
d=n==null
b=!d
if(b&&n<=a1)return A.jC(a,p,n)
o=A.IZ(p.q(0,i))
A:{if("pause"===e&&b){m=B.jn.IV(n-a1,1,o*1000)
p.FV(0,A.EF(["endsAt",null,"remainingMs",m,"remaining",B.jn.BU(m+999,1000)],u.N,u.z))
break A}if("resume"===e&&d){p.Y(0,h,A.Hs(a1+A.IZ(p.q(0,g)),0,A.Gg(2101,1,1).a-1))
p.Rz(0,g)
p.Rz(0,f)
break A}if("extend"===e){r=o+300
if(r>86400)throw A.J(A.PV("\u5355\u8f6e\u6700\u957f\u4e3a 24 \u5c0f\u65f6"))
if(b)p.Y(0,h,A.Hs(n+3e5,0,A.Gg(2101,1,1).a-1))
p.Y(0,i,r)
if(d){p.Y(0,g,J.bb(p.q(0,g),3e5))
p.Y(0,f,J.bb(p.q(0,f),300))}break A}if("cancel"===e)a.Y(0,k,l)}return l},
uC:function uC(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
y1:function y1(){},
OT:function OT(){},
Cg:function Cg(){},
fD:function fD(){},
EN:function EN(){},
m8:function m8(){},
qR:function qR(a){this.a=a},
KV:function KV(a){this.a=a},
Ip:function Ip(a){this.a=a},
nv(a){var t,s,r,q,p,o,n=a.f
if(n==null){t=A.nu("^\\d{4}-\\d{2}-\\d{2}$")
s=a.d
n=t.b.test(s)?s:null}if(n!=null){t=A.Gl(n)
return A.Gg(A.tJ(t),A.NS(t),A.jA(t))}t=new A.iP(A.tG(a.c,0,!1),0,!1)
r=A.Gg(A.tJ(t),A.NS(t),A.jA(t))
t=A.nu("^\\d{4}-W\\d{2}$")
s=a.d
if(t.b.test(s))q=B.Hy
else{t=A.nu("^\\d{4}-\\d{2}$")
q=t.b.test(s)?B.aS:null}if(q==null)return r
p=A.xf(q,s)
o=A.y3(q,s)
if(r.QK(p))t=p
else t=r.XC(o)?o:r
return t},
Zn(a,b,c){var t,s,r,q=a.z
if(q!=null===b)return a
t=A.DA(c)+"-"+B.xB.YX(B.jn["["](A.jA(c)),2,"0")
s=A.ev(a.Q,u.Y)
if(b)B.Nm.i(s,new A.th(t,null))
else{if(s.length!==0&&B.Nm.grZ(s).b==null){if(0<0||0>=s.length)return A.n(s,-1)
r=s.pop().a}else{q.toString
q=new A.iP(A.tG(q,0,!1),0,!1)
r=A.DA(q)+"-"+B.xB.YX(B.jn["["](A.jA(q)),2,"0")}if(B.xB.iM(r,t)<0)B.Nm.i(s,new A.th(r,t))}q=b?c.a:null
u.a4.a(s)
return new A.ae(a.a,a.b,a.c,a.d,a.e,a.f,a.r,a.w,a.x,a.y,q,s,a.as,a.at,c.a)},
If(a,b,c){var t,s,r=a.Q
if(r.length===0)return!1
t=A.DA(b)
s=B.xB.YX(B.jn["["](A.jA(b)),2,"0")
return B.Nm.Vr(r,new A.cR(A.DA(c)+"-"+B.xB.YX(B.jn["["](A.jA(c)),2,"0"),t+"-"+s))},
UL(a){var t,s=a.z
if(s==null)return null
t=a.Q
if(t.length!==0&&B.Nm.grZ(t).b==null)return A.Gl(B.Nm.grZ(t).a)
s=new A.iP(A.tG(s,0,!1),0,!1)
return A.Gg(A.tJ(s),A.NS(s),A.jA(s))},
lm(a,b){var t,s=A.Gg(A.tJ(b),A.NS(b),A.jA(b)),r=new A.iP(A.tG(a.at,0,!1),0,!1)
if(s.QK(A.Gg(A.tJ(r),A.NS(r),A.jA(r))))return!1
t=A.UL(a)
if(t!=null&&s.XC(t)||A.If(a,s,s))return!1
return a.d!==B.YI||B.Nm.tg(a.y,A.Gh(s))},
Yg(a){var t,s=B.xB.bS(a.b).length
if(s===0||s>40)throw A.J(A.q("\u4e60\u60ef\u540d\u79f0\u9700\u8981 1 \u5230 40 \u4e2a\u5b57"))
s=a.e
if(s<1||s>999)throw A.J(A.q("\u6b21\u6570\u5fc5\u987b\u5728 1 \u5230 999 \u4e4b\u95f4"))
t=a.y
if(t.length===0||B.Nm.Vr(t,new A.tv())||A.tM(t,A.t6(t).c).a!==t.length)throw A.J(A.q("\u81f3\u5c11\u9009\u62e9\u4e00\u4e2a\u6709\u6548\u661f\u671f\uff0c\u4e14\u4e0d\u80fd\u91cd\u590d"))
if(a.r===B.jX){t=a.w
s=t==null||t<1||t>s}else s=!1
if(s)throw A.J(A.q("\u4e34\u754c\u9608\u503c\u5fc5\u987b\u5728\u989d\u5ea6\u8303\u56f4\u5185"))},
tP(a,b,c){var t=A.t6(a)
return new A.oi(a,t.C("a2(1)").a(new A.m9(b,c)),t.C("oi<1>")).gB(0)},
iQ(a){return Math.max(1,B.CD.a3((a<1?1:a)/5))},
E6(a){var t,s=a.e
if(s<1)s=1
if(a.r===B.OD)return A.iQ(s)
t=a.w
if(t==null)t=A.iQ(s)
return Math.min(Math.max(1,t),s)},
Xp(a,b,c){var t,s,r,q,p
if(c.c!==B.P0)return!1
if(c.x===a)return!1
t=c.a
s=A.tP(b,t==null?-1:t,a)
r=c.e
if(r<1)r=1
q=A.E6(c)
p=r-s
if(p<=q)return!1
return p-1<=q},
Vk(a){if(a.a.c===B.ik)return a.c<a.d
return!0},
cR:function cR(a,b){this.a=a
this.b=b},
tv:function tv(){},
tU:function tU(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
m9:function m9(a,b){this.a=a
this.b=b},
pq:function pq(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
h4:function h4(a,b){this.a=a
this.b=b},
w9:function w9(a,b){this.a=a
this.b=b},
ov:function ov(a,b){this.a=a
this.b=b},
Rl:function Rl(a,b){this.a=a
this.b=b},
Td:function Td(a,b){this.a=a
this.b=b},
th:function th(a,b){this.a=a
this.b=b},
ae:function ae(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o},
L2:function L2(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
Md:function Md(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
Tv:function Tv(a,b,c){this.a=a
this.b=b
this.c=c},
ww(a8,a9,b0){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d="0",c=A.Gg(A.tJ(b0),A.NS(b0),A.jA(b0)),b=A.li(c),a=A.Gg(A.tJ(c),A.NS(c),A.jA(c)-1),a0=A.Gg(A.tJ(b),A.NS(b),A.jA(b)-7),a1=A.Gg(A.tJ(a),A.NS(a),A.jA(a)-7),a2=A.t6(a9),a3=a2.C("oi<1>"),a4=A.ev(new A.oi(a9,a2.C("a2(1)").a(new A.tK(a0)),a3),a3.C("cX.E")),a5=A.Fl(u.A,u.S),a6=A.DA(a0)+"-"+B.xB.YX(B.jn["["](A.jA(a0)),2,d),a7=A.DA(a)+"-"+B.xB.YX(B.jn["["](A.jA(a)),2,d)
for(a2=a8.length,t=0;t<a8.length;a8.length===a2||(0,A.lk)(a8),++t){s=a8[t]
a3=s.d
if(a3===a6)r=0
else r=a3<a6?-1:1
if(r>=0){if(a3===a7)r=0
else r=a3<a7?-1:1
r=r>0}else r=!0
if(r)continue
q=new A.mG(s.b,a3)
a3=a5.q(0,q)
a5.Y(0,q,(a3==null?0:a3)+1)}a2=a.a
a3=a.b
p=b
o=0
n=0
m=0
for(;;){r=p.a
if(r<=a2)r=r===a2&&p.b>a3
else r=!0
if(!!r)break
l=A.Gg(A.tJ(p),A.NS(p),A.jA(p)-7)
k=B.xB.YX(B.jn["["](A.tJ(p)),4,d)+"-"+B.xB.YX(B.jn["["](A.NS(p)),2,d)+"-"+B.xB.YX(B.jn["["](A.jA(p)),2,d)
j=B.xB.YX(B.jn["["](A.tJ(l)),4,d)+"-"+B.xB.YX(B.jn["["](A.NS(l)),2,d)+"-"+B.xB.YX(B.jn["["](A.jA(l)),2,d)
for(r=a4.length,t=0;t<a4.length;a4.length===r||(0,A.lk)(a4),++t){i=a4[t]
if(!A.lm(i,p)||!A.lm(i,l))continue;++o
h=i.a
h.toString
g=a5.q(0,new A.mG(h,k))
if(g==null)g=0
f=i.e
e=f<1
if(g>=(e?1:f))++n
h=a5.q(0,new A.mG(h,j))
if(h==null)h=0
if(h>=(e?1:f))++m}p=A.Gg(A.tJ(p),A.NS(p),A.jA(p)+1)}return new A.TK(b,a,a0,a1,a4.length,o,n,m)},
TK:function TK(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
tK:function tK(a){this.a=a},
Cp(a,b,c){var t=A.QI([],u.bh)
t=new A.WK(A.Gg(A.tJ(c),A.NS(c),A.jA(c)),t,A.Fl(u.i,u.C))
t.rR(a,b,c)
return t},
qE(a){var t,s,r,q,p,o=A.Fl(u.N,u.S)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.lk)(a),++s){r=a[s]
q=r.f
if(q==null){p=A.nv(r)
q=B.xB.YX(B.jn["["](A.tJ(p)),4,"0")+"-"+B.xB.YX(B.jn["["](A.NS(p)),2,"0")+"-"+B.xB.YX(B.jn["["](A.jA(p)),2,"0")}p=o.q(0,q)
o.Y(0,q,(p==null?0:p)+1)}return o},
QV(a,b,c){var t,s=A.QI([],u.t),r=c.a,q=c.b,p=b
for(;;){t=p.a
if(t<=r)t=t===r&&p.b>q
else t=!0
if(!!t)break
t=a.q(0,B.xB.YX(B.jn["["](A.tJ(p)),4,"0")+"-"+B.xB.YX(B.jn["["](A.NS(p)),2,"0")+"-"+B.xB.YX(B.jn["["](A.jA(p)),2,"0"))
s.push(t==null?0:t)
p=A.Gg(A.tJ(p),A.NS(p),A.jA(p)+1)}return s},
N4:function N4(a,b){this.a=a
this.b=b},
xU:function xU(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
at:function at(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
WK:function WK(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.e=_.d=$},
u5:function u5(){},
GR:function GR(a){this.a=a},
VO:function VO(){},
HV:function HV(a,b,c){this.a=a
this.b=b
this.c=c},
ci:function ci(a,b,c){this.a=a
this.b=b
this.c=c},
ZT:function ZT(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.r=_.f=null},
Hz(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f
u.P.a(a)
t=A.Uc(a.q(0,"id"))
s=A.B(a.q(0,"name"))
r=A.kw(B.eo,A.B(a.q(0,"type")),u.x)
q=A.kw(B.Os,A.B(a.q(0,"period")),u.i)
p=A.IZ(a.q(0,"target"))
o=a.q(0,"colorToken")
o=A.B(o==null?"blue":o)
n=a.q(0,"thresholdMode")
n=A.kw(B.fJ,A.B(n==null?"auto":n),u.E)
m=A.Uc(a.q(0,"fixedThreshold"))
l=A.t(a.q(0,"lastWarnedCycleKey"))
k=u.R
j=A.PW(k.a(a.q(0,"weekdays")),!0,u.S)
i=A.Uc(a.q(0,"archivedAt"))
h=A.QI([],u._)
g=a.q(0,"pausedPeriods")
k=J.I(k.a(g==null?B.hU:g))
while(k.G()){f=k.gl()
g=J.U6(f)
h.push(new A.th(A.B(g.q(f,"start")),A.t(g.q(f,"end"))))}k=a.q(0,"sortOrder")
return new A.ae(t,s,r,q,p,o,n,m,l,j,i,h,A.IZ(k==null?0:k),A.IZ(a.q(0,"createdAt")),A.IZ(a.q(0,"updatedAt")))},
r0(a){var t,s,r,q,p,o
u.P.a(a)
t=A.Uc(a.q(0,"id"))
s=A.IZ(a.q(0,"habitId"))
r=A.IZ(a.q(0,"occurredAtEpochMillis"))
q=A.t(a.q(0,"localDate"))
p=A.B(a.q(0,"cycleKey"))
o=a.q(0,"note")
return new A.L2(t,s,r,p,A.B(o==null?"":o),q)},
rN(b7,b8){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5=null,b6="today"
switch(b7){case"planner":t=A.Li(b8.q(0,"planner"),b5)
s=b5
switch(b8.q(0,"op")){case"merge":r=u.S
q=u.P.a(b8.q(0,"ids")).eh(0,new A.uO(),r,r)
r=A.Lh(q).C("Gp<1>")
A.xi(t,A.Li(b8.q(0,"incoming"),A.Qv(new A.Gp(q,r),r.C("cX.E"))),q)
break
case"unlink":A.Wj(t,A.IZ(b8.q(0,"habitId")))
break
default:s=A.C7(t,b8,A.IZ(b8.q(0,"now")))}r=A.Fl(u.N,u.P)
r.Y(0,"planner",t)
if(s!=null)r.Y(0,"record",s)
return r
case"snapshot":r=u.j
p=u.P
o=J.El(r.a(b8.q(0,"habits")),p)
n=o.$ti
m=n.C("A8<ar.E,ae>")
l=A.ev(new A.A8(o,n.C("ae(ar.E)").a(A.cG()),m),m.C("aL.E"))
r=J.El(r.a(b8.q(0,"events")),p)
p=r.$ti
o=p.C("A8<ar.E,L2>")
r=A.ev(new A.A8(r,p.C("L2(ar.E)").a(A.U0()),o),o.C("aL.E"))
$.wH=r
$.MT=l
$.cI=null
$.rr.V1(0)
r=$.MT
p=A.t6(r)
$.rr.ZD(new A.A8(r,p.C("N3<KN,ae>(1)").a(new A.Of()),p.C("A8<1,N3<KN,ae>>")))
return b5
case"validateHabit":A.Yg(A.Hz(b8))
return b5
case"archive":k=A.Zn(A.Hz(u.P.a(b8.q(0,"habit"))),A.p8(b8.q(0,"archived")),new A.iP(A.tG(A.IZ(b8.q(0,"now")),0,!1),0,!1))
r=A.QI([],u.l)
for(p=k.Q,o=p.length,n=u.N,m=u.u,j=0;j<p.length;p.length===o||(0,A.lk)(p),++j){i=p[j]
r.push(A.EF(["start",i.a,"end",i.b],n,m))}return A.EF(["archivedAt",k.z,"updatedAt",k.ax,"pausedPeriods",r],n,u.X)
case"validateRecord":r=$.rr.q(0,b8.q(0,"id"))
r.toString
h=A.Gl(A.B(b8.q(0,"date")))
g=A.Gl(A.B(b8.q(0,b6)))
if(A.Gg(A.tJ(h),A.NS(h),A.jA(h)).XC(A.Gg(A.tJ(g),A.NS(g),A.jA(g))))A.v(A.q("\u4e0d\u80fd\u8bb0\u5f55\u672a\u6765\u7684\u65e5\u671f"))
if(r.z!=null)A.v(A.PV("\u8bf7\u5148\u6062\u590d\u8fd9\u4e2a\u4e60\u60ef\uff0c\u518d\u6dfb\u52a0\u8bb0\u5f55"))
if(A.If(r,h,h))A.v(A.q("\u8be5\u65e5\u671f\u5904\u4e8e\u4e60\u60ef\u5f52\u6863\u671f\u95f4"))
if(!A.lm(r,h))A.v(A.q("\u8be5\u65e5\u671f\u65e9\u4e8e\u521b\u5efa\u65e5\u671f\u6216\u4e0d\u662f\u8ba1\u5212\u65e5"))
p=$.wH
o=r.d
f=A.SA(o,h)
n=r.a
e=A.tP(p,n==null?-1:n,f)
p=r.e
if(p<1)p=1
A.E6(r)
p=A.Vk(new A.tU(r,f,e,p))
return A.EF(["allowed",p,"cycleKey",f,"warn",f===A.SA(o,g)&&A.Xp(f,$.wH,r)],u.N,u.K)
case"cycleKey":return A.SA(A.kw(B.Os,A.B(b8.q(0,"period")),u.i),A.Gl(A.B(b8.q(0,"date"))))
case"validateBackup":r=A.B(b8.q(0,"text"))
if(B.Qk.WJ(r).length>10485760)A.v(B.bS)
p=A.nu("^\\uFEFF")
return A.zo(A.EP(A.zC(B.Ct.p(A.bR(r,p,"",0),b5))))
case"csv":return A.vb($.MT,$.wH)
case"templates":r=A.QI([],u.J)
for(p=u.N,o=u.K,j=0;j<8;++j){d=B.aa[j]
r.push(A.EF(["id",d.a,"name",d.b,"description",d.c,"type",d.d.b,"period",d.e.b,"target",d.f,"weekdays",d.r],p,o))}return r
case"weeklyReview":r=$.MT
c=A.ww($.wH,r,A.Gl(A.B(b8.q(0,b6))))
r=c.a
p=A.DA(r)
o=B.xB.YX(B.jn["["](A.jA(r)),2,"0")
n=c.b
m=A.DA(n)
b=B.xB.YX(B.jn["["](A.jA(n)),2,"0")
a=c.c
a0=A.DA(a)
a=B.xB.YX(B.jn["["](A.jA(a)),2,"0")
a1=c.d
a2=A.DA(a1)
a1=B.xB.YX(B.jn["["](A.jA(a1)),2,"0")
a3=c.f
a4=c.r
a5=c.w
r=n.QK(r)
n=a3>0
a6=n?B.CD.zQ(a4*100/a3):b5
a7=n?B.CD.zQ(a5*100/a3):b5
return A.EF(["currentStart",p+"-"+o,"currentEnd",m+"-"+b,"previousStart",a0+"-"+a,"previousEnd",a2+"-"+a1,"eligibleHabitCount",c.e,"scheduledCount",a3,"completedCount",a4,"previousCompletedCount",a5,"completedDelta",a4-a5,"hasEndedDays",!r,"hasComparison",n,"currentRatePercent",a6,"previousRatePercent",a7],u.N,u.X)
case"stats":a8=A.Gl(A.B(b8.q(0,"start")))
a9=A.Gl(A.B(b8.q(0,"end")))
g=A.Gl(A.B(b8.q(0,b6)))
r=$.cI
if(!J.cf(r==null?b5:r.a,g)){r=$.MT
$.cI=A.Cp($.wH,r,g)}b0=$.cI
b1=b0.CS(a9,a8)
r=b1.gkg()
p=b1.gow()
o=b0.d
o===$&&A.Q4()
n=A.Gg(A.tJ(a8),A.NS(a8),A.jA(a8))
m=b0.a
o=A.QV(o,n,a9.XC(m)?m:A.Gg(A.tJ(a9),A.NS(a9),A.jA(a9)))
b2=b0.e
if(b2===$){b3=b0.nN()
b0.e!==$&&A.kL()
b0.e=b3
b2=b3}n=A.QI([],u.d)
for(m=b1.r,b=m.length,a=u.N,a0=u.S,a1=u.X,j=0;j<m.length;m.length===b||(0,A.lk)(m),++j){b4=m[j]
a2=b4.f
n.push(A.EF(["habitId",b4.a.a,"endedCycleCount",b4.b,"metCycleCount",b4.c,"recordCount",b4.d,"oneTimeCompletedCount",b4.e,"streak",A.EF(["current",a2.a,"longest",a2.b],a,a0)],a,a1))}return A.EF(["goalEndedCycles",b1.a,"goalMetCycles",b1.b,"quotaEndedCycles",b1.c,"quotaHeldCycles",b1.d,"goalRatePercent",r,"quotaRatePercent",p,"totalRecords",b1.e,"oneTimeGoalCompletedCount",b1.f,"trend",o,"currentGoalStreak",b2,"summaries",n],a,a1)
default:throw A.J(A.PV("\u672a\u77e5\u9886\u57df\u64cd\u4f5c"))}},
E2(){var t,s=new A.e()
if(typeof s=="function")A.v(A.q("Attempting to rewrap a JS function."))
t=function(a,b){return function(c,d){return a(b,c,d,arguments.length)}}(A.F,s)
t[$.C()]=s
v.G.xingzhiDomain=t},
uO:function uO(){},
Of:function Of(){},
e:function e(){},
Jg(a){return v.mangledGlobalNames[a]},
pR(a){throw A.r(A.G(a),new Error())},
Q4(){throw A.r(A.la(""),new Error())},
SQ(){throw A.r(A.RI(""),new Error())},
kL(){throw A.r(A.G(""),new Error())},
F(a,b,c,d){u.Z.a(a)
A.IZ(d)
if(d>=2)return a.$2(b,c)
if(d===1)return a.$1(b)
return a.$0()},
DA(a){return B.xB.YX(B.jn["["](A.tJ(a)),4,"0")+"-"+B.xB.YX(B.jn["["](A.NS(a)),2,"0")},
li(a){var t=A.Gg(A.tJ(a),A.NS(a),A.jA(a))
return A.Gg(A.tJ(t),A.NS(t),A.jA(t)-(A.Gh(t)-1))},
SA(a,b){var t,s,r,q,p,o
switch(a.a){case 0:return A.DA(b)+"-"+B.xB.YX(B.jn["["](A.jA(b)),2,"0")
case 1:t=A.li(b)
s=A.Gg(A.tJ(t),A.NS(t),A.jA(t)+3)
r=A.tJ(s)
q=A.li(A.Gg(r,1,4))
p=A.h8(A.tJ(s),A.NS(s),A.jA(s))
o=A.h8(A.tJ(q),A.NS(q),A.jA(q))
return""+r+"-W"+B.xB.YX(B.jn["["](1+B.jn.BU(B.jn.BU(p.b-o.b+1000*(p.a-o.a),864e8),7)),2,"0")
case 2:return A.DA(b)
case 3:return"once"}},
xf(a,b){var t,s,r,q,p,o
switch(a.a){case 0:return A.Gl(b)
case 2:return A.Gl(b+"-01")
case 1:t=A.nu("^(\\d{4})-W(\\d{2})$").ej(b)
if(t==null)throw A.J(A.cD("Invalid weekly cycle key: "+b,null))
s=t.b
if(1>=s.length)return A.n(s,1)
r=s[1]
r.toString
q=A.QA(r)
if(2>=s.length)return A.n(s,2)
s=s[2]
s.toString
p=A.QA(s)
o=A.li(A.Gg(q,1,4))
return A.Gg(A.tJ(o),A.NS(o),A.jA(o)+(p-1)*7)
case 3:throw A.J(A.L3(b,"key","once has no start date"))}},
y3(a,b){var t=A.xf(a,b)
switch(a.a){case 0:return t
case 1:return A.Gg(A.tJ(t),A.NS(t),A.jA(t)+6)
case 2:return A.Gg(A.tJ(t),A.NS(t)+1,0)
case 3:throw A.J(A.L3(b,"key","once has no end date"))}},
Bn(a,b,c){return new A.q4(A.DX(a,b,c),u.aJ)},
DX(a,b,c){return function(){var t=a,s=b,r=c
var q=0,p=2,o=[],n,m,l,k,j,i
return function $async$Bn(d,e,f){if(e===1){o.push(f)
q=p}for(;;)switch(q){case 0:if(t===B.Nc){q=1
break}A:{n=B.Hy===t
if(n){m=A.li(s)
break A}if(B.aS===t){m=A.Gg(A.tJ(s),A.NS(s),1)
break A}m=A.Gg(A.tJ(s),A.NS(s),A.jA(s))
break A}l=B.aS===t
k=r.a
j=r.b
i=m
case 3:m=i.a
if(m<=k)m=m===k&&i.b>j
else m=!0
if(!!m){q=4
break}B:{if(n){m=A.Gg(A.tJ(i),A.NS(i),A.jA(i)+6)
break B}if(l){m=A.Gg(A.tJ(i),A.NS(i)+1,0)
break B}m=i
break B}q=5
return d.b=new A.hJ(i,A.SA(t,i),m),1
case 5:i=A.Gg(A.tJ(m),A.NS(m),A.jA(m)+1)
q=3
break
case 4:case 1:return 0
case 2:return d.c=o.at(-1),3}}}}},B={}
var w=[A,J,B]
var $={}
A.FK.prototype={}
J.vB.prototype={
DN(a,b){return a===b},
giO(a){return A.eQ(a)},
"["(a){return"Instance of '"+A.lh(a)+"'"},
gbx(a){return A.Kx(A.VU(this))}}
J.yE.prototype={
"["(a){return String(a)},
giO(a){return a?519018:218159},
gbx(a){return A.Kx(u.y)},
$iy5:1,
$ia2:1}
J.PE.prototype={
DN(a,b){return null==b},
"["(a){return"null"},
giO(a){return 0},
$iy5:1}
J.J5.prototype={$ivm:1}
J.zh.prototype={
giO(a){return 0},
"["(a){return String(a)}}
J.iC.prototype={}
J.kd.prototype={}
J.c5.prototype={
"["(a){var t=a[$.wQ()]
if(t==null)t=a[$.C()]
if(t==null)return this.u(a)
return"JavaScript function for "+J.Rh(t)},
$iEH:1}
J.yP.prototype={
giO(a){return 0},
"["(a){return String(a)}}
J.Dw.prototype={
giO(a){return 0},
"["(a){return String(a)}}
J.jd.prototype={
dr(a,b){return new A.jV(a,A.t6(a).C("@<1>").m(b).C("jV<1,2>"))},
i(a,b){A.t6(a).c.a(b)
a.$flags&1&&A.cW(a,29)
a.push(b)},
Nk(a,b){A.t6(a).C("a2(1)").a(b)
a.$flags&1&&A.cW(a,16)
this.LP(a,b,!0)},
LP(a,b,c){var t,s,r,q,p
A.t6(a).C("a2(1)").a(b)
t=[]
s=a.length
for(r=0;r<s;++r){q=a[r]
if(!b.$1(q))t.push(q)
if(a.length!==s)throw A.J(A.a4(a))}p=t.length
if(p===s)return
this.sB(a,p)
for(r=0;r<t.length;++r)a[r]=t[r]},
ev(a,b){var t=A.t6(a)
return new A.oi(a,t.C("a2(1)").a(b),t.C("oi<1>"))},
FV(a,b){var t
A.t6(a).C("cX<1>").a(b)
a.$flags&1&&A.cW(a,"addAll",2)
if(Array.isArray(b)){this.Kh(a,b)
return}for(t=J.I(b);t.G();)a.push(t.gl())},
Kh(a,b){var t,s
u.b.a(b)
t=b.length
if(t===0)return
if(a===b)throw A.J(A.a4(a))
for(s=0;s<t;++s)a.push(b[s])},
V1(a){a.$flags&1&&A.cW(a,"clear","clear")
a.length=0},
E2(a,b,c){var t=A.t6(a)
return new A.A8(a,t.m(c).C("1(2)").a(b),t.C("@<1>").m(c).C("A8<1,2>"))},
eR(a,b){return A.j5(a,b,null,A.t6(a).c)},
F(a,b){if(!(b>=0&&b<a.length))return A.n(a,b)
return a[b]},
grZ(a){var t=a.length
if(t>0)return a[t-1]
throw A.J(A.Wp())},
YW(a,b,c,d,e){var t,s,r,q
A.t6(a).C("cX<1>").a(d)
a.$flags&2&&A.cW(a,5)
A.jB(b,c,a.length)
t=c-b
if(t===0)return
A.k1(e,"skipCount")
s=A.Lh(d)
s=A.GJ(J.A5(d.a,e),s.c,s.y[1])
s=A.ev(s,A.Lh(s).C("cX.E"))
s.$flags=1
r=s
if(t>r.length)throw A.J(A.aD())
if(0<b)for(q=t-1;q>=0;--q){if(!(q>=0&&q<r.length))return A.n(r,q)
a[b+q]=r[q]}else for(q=0;q<t;++q){if(!(q>=0&&q<r.length))return A.n(r,q)
a[b+q]=r[q]}},
Vr(a,b){var t,s
A.t6(a).C("a2(1)").a(b)
t=a.length
for(s=0;s<t;++s){if(b.$1(a[s]))return!0
if(a.length!==t)throw A.J(A.a4(a))}return!1},
gJS(a){return new A.iK(a,A.t6(a).C("iK<1>"))},
GT(a,b){var t,s,r,q,p,o=A.t6(a)
o.C("KN(1,1)?").a(b)
a.$flags&2&&A.cW(a,"sort")
t=a.length
if(t<2)return
if(b==null)b=J.NE()
if(t===2){s=a[0]
r=a[1]
o=b.$2(s,r)
if(typeof o!=="number")return o.os()
if(o>0){a[0]=r
a[1]=s}return}q=0
if(o.c.b(null))for(p=0;p<a.length;++p)if(a[p]===void 0){a[p]=null;++q}a.sort(A.tR(b,2))
if(q>0)this.Bj(a,q)},
Jd(a){return this.GT(a,null)},
Bj(a,b){var t,s=a.length
for(;t=s-1,s>0;s=t)if(a[t]===null){a[t]=void 0;--b
if(b===0)break}},
tg(a,b){var t
for(t=0;t<a.length;++t)if(J.cf(a[t],b))return!0
return!1},
gl0(a){return a.length===0},
gM(a){return a.length!==0},
"["(a){return A.tA(a,"[","]")},
gkz(a){return new J.m1(a,a.length,A.t6(a).C("m1<1>"))},
giO(a){return A.eQ(a)},
gB(a){return a.length},
sB(a,b){a.$flags&1&&A.cW(a,"set length","change the length of")
if(b<0)throw A.J(A.TE(b,0,null,"newLength",null))
if(b>a.length)A.t6(a).c.a(null)
a.length=b},
q(a,b){A.IZ(b)
if(!(b>=0&&b<a.length))throw A.J(A.j(a,b))
return a[b]},
Y(a,b,c){A.IZ(b)
A.t6(a).c.a(c)
a.$flags&2&&A.cW(a)
if(!(b>=0&&b<a.length))throw A.J(A.j(a,b))
a[b]=c},
Bz(a,b){var t=A.t6(a)
t.C("zM<1>").a(b)
t=A.ev(a,t.c)
this.FV(t,b)
return t},
aT(a,b){var t
A.t6(a).C("a2(1)").a(b)
if(0>=a.length)return-1
for(t=0;t<a.length;++t)if(b.$1(a[t]))return t
return-1},
$ibQ:1,
$icX:1,
$izM:1}
J.BC.prototype={
R(a){var t,s,r
if(!Array.isArray(a))return null
t=a.$flags|0
if((t&4)!==0)s="const, "
else if((t&2)!==0)s="unmodifiable, "
else s=(t&1)!==0?"fixed, ":""
r="Instance of '"+A.lh(a)+"'"
if(s==="")return r
return r+" ("+s+"length: "+a.length+")"}}
J.Po.prototype={}
J.m1.prototype={
gl(){var t=this.d
return t==null?this.$ti.c.a(t):t},
G(){var t,s=this,r=s.a,q=r.length
if(s.b!==q){r=A.lk(r)
throw A.J(r)}t=s.c
if(t>=q){s.d=null
return!1}s.d=r[t]
s.c=t+1
return!0},
$iAn:1}
J.qI.prototype={
iM(a,b){var t
A.z5(b)
if(a<b)return-1
else if(a>b)return 1
else if(a===b){if(a===0){t=this.gzP(b)
if(this.gzP(a)===t)return 0
if(this.gzP(a))return-1
return 1}return 0}else if(isNaN(a)){if(isNaN(b))return 0
return 1}else return-1},
gzP(a){return a===0?1/a<0:a<0},
a3(a){var t,s
if(a>=0){if(a<=2147483647){t=a|0
return a===t?t:t+1}}else if(a>=-2147483648)return a|0
s=Math.ceil(a)
if(isFinite(s))return s
throw A.J(A.u0(""+a+".ceil()"))},
zQ(a){if(a>0){if(a!==1/0)return Math.round(a)}else if(a>-1/0)return 0-Math.round(0-a)
throw A.J(A.u0(""+a+".round()"))},
IV(a,b,c){if(B.jn.iM(b,c)>0)throw A.J(A.tL(b))
if(this.iM(a,b)<0)return b
if(this.iM(a,c)>0)return c
return a},
"["(a){if(a===0&&1/a<0)return"-0.0"
else return""+a},
giO(a){var t,s,r,q,p=a|0
if(a===p)return p&536870911
t=Math.abs(a)
s=Math.log(t)/0.6931471805599453|0
r=Math.pow(2,s)
q=t<1?t/r:r/t
return((q*9007199254740992|0)+(q*3542243181176521|0))*599197+s*1259&536870911},
Bz(a,b){return a+b},
Ix(a,b){return a*b},
zY(a,b){var t=a%b
if(t===0)return 0
if(t>0)return t
return t+b},
BU(a,b){return(a|0)===a?a/b|0:this.DJ(a,b)},
DJ(a,b){var t=a/b
if(t>=-2147483648&&t<=2147483647)return t|0
if(t>0){if(t!==1/0)return Math.floor(t)}else if(t>-1/0)return Math.ceil(t)
throw A.J(A.u0("Result of truncating division is "+A.E(t)+": "+A.E(a)+" ~/ "+b))},
A(a,b){var t
if(a>0)t=this.U(a,b)
else{t=b>31?31:b
t=a>>t>>>0}return t},
U(a,b){return b>31?0:a>>>b},
os(a,b){return a>b},
gbx(a){return A.Kx(u.H)},
$ifR:1,
$ilf:1}
J.im.prototype={
gbx(a){return A.Kx(u.S)},
$iy5:1,
$iKN:1}
J.kD.prototype={
gbx(a){return A.Kx(u.V)},
$iy5:1}
J.Dr.prototype={
Bz(a,b){A.B(b)
return a+b},
nC(a,b){var t=b.length
if(t>a.length)return!1
return b===a.substring(0,t)},
Nj(a,b,c){return a.substring(b,A.jB(b,c,a.length))},
bS(a){var t,s,r,q=a.trim(),p=q.length
if(p===0)return q
if(0>=p)return A.n(q,0)
if(q.charCodeAt(0)===133){t=J.mm(q,1)
if(t===p)return""}else t=0
s=p-1
if(!(s>=0))return A.n(q,s)
r=q.charCodeAt(s)===133?J.c1(q,s):p
if(t===0&&r===p)return q
return q.substring(t,r)},
Ix(a,b){var t,s
if(0>=b)return""
if(b===1||a.length===0)return a
if(b!==b>>>0)throw A.J(B.Eq)
for(t=a,s="";;){if((b&1)===1)s=t+s
b=b>>>1
if(b===0)break
t+=t}return s},
YX(a,b,c){var t=b-a.length
if(t<=0)return a
return this.Ix(c,t)+a},
tg(a,b){return A.m2(a,b,0)},
iM(a,b){var t
A.B(b)
if(a===b)t=0
else t=a<b?-1:1
return t},
"["(a){return a},
giO(a){var t,s,r
for(t=a.length,s=0,r=0;r<t;++r){s=s+a.charCodeAt(r)&536870911
s=s+((s&524287)<<10)&536870911
s^=s>>6}s=s+((s&67108863)<<3)&536870911
s^=s>>11
return s+((s&16383)<<15)&536870911},
gbx(a){return A.Kx(u.N)},
gB(a){return a.length},
q(a,b){A.IZ(b)
if(b>=a.length)throw A.J(A.j(a,b))
return a[b]},
$iy5:1,
$ifR:1,
$ivX:1,
$iqU:1}
A.BR.prototype={
gkz(a){return new A.Cf(J.I(this.gON()),A.Lh(this).C("Cf<1,2>"))},
gB(a){return J.H(this.gON())},
gl0(a){return J.uU(this.gON())},
gM(a){return J.RS(this.gON())},
eR(a,b){var t=A.Lh(this)
return A.GJ(J.A5(this.gON(),b),t.c,t.y[1])},
F(a,b){return A.Lh(this).y[1].a(J.GA(this.gON(),b))},
"["(a){return J.Rh(this.gON())}}
A.Cf.prototype={
G(){return this.a.G()},
gl(){return this.$ti.y[1].a(this.a.gl())},
$iAn:1}
A.Zy.prototype={
gON(){return this.a}}
A.ol.prototype={$ibQ:1}
A.Uq.prototype={
q(a,b){return this.$ti.y[1].a(J.x9(this.a,A.IZ(b)))},
Y(a,b,c){var t=this.$ti
J.u9(this.a,A.IZ(b),t.c.a(t.y[1].a(c)))},
sB(a,b){J.xp(this.a,b)},
i(a,b){var t=this.$ti
J.Zo(this.a,t.c.a(t.y[1].a(b)))},
Nk(a,b){J.nK(this.a,new A.B0(this,this.$ti.C("a2(2)").a(b)))},
YW(a,b,c,d,e){var t=this.$ti
J.Ns(this.a,b,c,A.GJ(t.C("cX<2>").a(d),t.y[1],t.c),e)},
vg(a,b,c,d){return this.YW(0,b,c,d,0)},
$ibQ:1,
$izM:1}
A.B0.prototype={
$1(a){var t=this.a.$ti
return this.b.$1(t.y[1].a(t.c.a(a)))},
$S(){return this.a.$ti.C("a2(1)")}}
A.jV.prototype={
dr(a,b){return new A.jV(this.a,this.$ti.C("@<1>").m(b).C("jV<1,2>"))},
gON(){return this.a}}
A.SH.prototype={
"["(a){return"LateInitializationError: "+this.a}}
A.zl.prototype={}
A.bQ.prototype={}
A.aL.prototype={
gkz(a){var t=this
return new A.a7(t,t.gB(t),A.Lh(t).C("a7<aL.E>"))},
gl0(a){return this.gB(this)===0},
zV(a,b){var t,s,r,q=this,p=q.gB(q)
if(b.length!==0){if(p===0)return""
t=A.E(q.F(0,0))
if(p!==q.gB(q))throw A.J(A.a4(q))
for(s=t,r=1;r<p;++r){s=s+b+A.E(q.F(0,r))
if(p!==q.gB(q))throw A.J(A.a4(q))}return s.charCodeAt(0)==0?s:s}else{for(r=0,s="";r<p;++r){s+=A.E(q.F(0,r))
if(p!==q.gB(q))throw A.J(A.a4(q))}return s.charCodeAt(0)==0?s:s}},
E2(a,b,c){var t=A.Lh(this)
return new A.A8(this,t.m(c).C("1(aL.E)").a(b),t.C("@<aL.E>").m(c).C("A8<1,2>"))},
eR(a,b){return A.j5(this,b,null,A.Lh(this).C("aL.E"))},
zH(a){var t,s=this,r=A.Ls(A.Lh(s).C("aL.E"))
for(t=0;t<s.gB(s);++t)r.i(0,s.F(0,t))
return r}}
A.nH.prototype={
gUD(){var t=J.H(this.a),s=this.c
if(s==null||s>t)return t
return s},
gAs(){var t=J.H(this.a),s=this.b
if(s>t)return t
return s},
gB(a){var t,s=J.H(this.a),r=this.b
if(r>=s)return 0
t=this.c
if(t==null||t>=s)return s-r
return t-r},
F(a,b){var t=this,s=t.gAs()+b
if(b<0||s>=t.gUD())throw A.J(A.xF(b,t.gB(0),t,"index"))
return J.GA(t.a,s)},
eR(a,b){var t,s,r=this
A.k1(b,"count")
t=r.b+b
s=r.c
if(s!=null&&t>=s)return new A.MB(r.$ti.C("MB<1>"))
return A.j5(r.a,t,s,r.$ti.c)},
tt(a,b){var t,s,r,q=this,p=q.b,o=q.a,n=J.U6(o),m=n.gB(o),l=q.c
if(l!=null&&l<m)m=l
t=m-p
if(t<=0){o=J.Qi(0,q.$ti.c)
return o}s=A.O8(t,n.F(o,p),!1,q.$ti.c)
for(r=1;r<t;++r){B.Nm.Y(s,r,n.F(o,p+r))
if(n.gB(o)<m)throw A.J(A.a4(q))}return s}}
A.a7.prototype={
gl(){var t=this.d
return t==null?this.$ti.c.a(t):t},
G(){var t,s=this,r=s.a,q=J.U6(r),p=q.gB(r)
if(s.b!==p)throw A.J(A.a4(r))
t=s.c
if(t>=p){s.d=null
return!1}s.d=q.F(r,t);++s.c
return!0},
$iAn:1}
A.i1.prototype={
gkz(a){var t=this.a
return new A.MH(t.gkz(t),this.b,A.Lh(this).C("MH<1,2>"))},
gB(a){var t=this.a
return t.gB(t)},
gl0(a){var t=this.a
return t.gl0(t)},
F(a,b){var t=this.a
return this.b.$1(t.F(t,b))}}
A.xy.prototype={$ibQ:1}
A.MH.prototype={
G(){var t=this,s=t.b
if(s.G()){t.a=t.c.$1(s.gl())
return!0}t.a=null
return!1},
gl(){var t=this.a
return t==null?this.$ti.y[1].a(t):t},
$iAn:1}
A.A8.prototype={
gB(a){return J.H(this.a)},
F(a,b){return this.b.$1(J.GA(this.a,b))}}
A.oi.prototype={
gkz(a){return new A.SO(J.I(this.a),this.b,this.$ti.C("SO<1>"))}}
A.SO.prototype={
G(){var t,s
for(t=this.a,s=this.b;t.G();)if(s.$1(t.gl()))return!0
return!1},
gl(){return this.a.gl()},
$iAn:1}
A.AM.prototype={
eR(a,b){A.UI(b,"count",u.S)
A.k1(b,"count")
return new A.AM(this.a,this.b+b,A.Lh(this).C("AM<1>"))},
gkz(a){var t=this.a
return new A.U1(t.gkz(t),this.b,A.Lh(this).C("U1<1>"))}}
A.Zf.prototype={
gB(a){var t=this.a,s=t.gB(t)-this.b
if(s>=0)return s
return 0},
eR(a,b){A.UI(b,"count",u.S)
A.k1(b,"count")
return new A.Zf(this.a,this.b+b,this.$ti)},
$ibQ:1}
A.U1.prototype={
G(){var t,s
for(t=this.a,s=0;s<this.b;++s)t.G()
this.b=0
return t.G()},
gl(){return this.a.gl()},
$iAn:1}
A.MB.prototype={
gkz(a){return B.Gw},
gl0(a){return!0},
gB(a){return 0},
F(a,b){throw A.J(A.TE(b,0,0,"index",null))},
eR(a,b){A.k1(b,"count")
return this}}
A.Fu.prototype={
G(){return!1},
gl(){throw A.J(A.Wp())},
$iAn:1}
A.SU.prototype={
sB(a,b){throw A.J(A.u0("Cannot change the length of a fixed-length list"))},
i(a,b){A.zK(a).C("SU.E").a(b)
throw A.J(A.u0("Cannot add to a fixed-length list"))},
Nk(a,b){A.zK(a).C("a2(SU.E)").a(b)
throw A.J(A.u0("Cannot remove from a fixed-length list"))}}
A.iK.prototype={
gB(a){return J.H(this.a)},
F(a,b){var t=this.a,s=J.U6(t)
return s.F(t,s.gB(t)-1-b)}}
A.QC.prototype={}
A.mG.prototype={$r:"+(1,2)",$s:1}
A.hJ.prototype={$r:"+first,key,last(1,2,3)",$s:2}
A.vI.prototype={
gl(){var t=this.d
return t==null?this.$ti.c.a(t):t},
G(){var t=this,s=t.c
if(s>=t.b){t.d=null
return!1}t.d=t.a[s]
t.c=s+1
return!0},
$iAn:1}
A.hh.prototype={
i(a,b){A.Lh(this).c.a(b)
A.Wz()}}
A.XX.prototype={
gB(a){return this.b},
gl0(a){return this.b===0},
gM(a){return this.b!==0},
gkz(a){var t,s=this,r=s.$keys
if(r==null){r=Object.keys(s.a)
s.$keys=r}t=r
return new A.vI(t,t.length,s.$ti.C("vI<1>"))},
tg(a,b){if(typeof b!="string")return!1
if("__proto__"===b)return!1
return this.a.hasOwnProperty(b)}}
A.rY.prototype={}
A.Zr.prototype={
j(a){var t,s,r=this,q=new RegExp(r.a).exec(a)
if(q==null)return null
t=Object.create(null)
s=r.b
if(s!==-1)t.arguments=q[s+1]
s=r.c
if(s!==-1)t.argumentsExpr=q[s+1]
s=r.d
if(s!==-1)t.expr=q[s+1]
s=r.e
if(s!==-1)t.method=q[s+1]
s=r.f
if(s!==-1)t.receiver=q[s+1]
return t}}
A.W0.prototype={
"["(a){return"Null check operator used on a null value"}}
A.az.prototype={
"["(a){var t,s=this,r="NoSuchMethodError: method not found: '",q=s.b
if(q==null)return"NoSuchMethodError: "+s.a
t=s.c
if(t==null)return r+q+"' ("+s.a+")"
return r+q+"' on '"+t+"' ("+s.a+")"}}
A.vV.prototype={
"["(a){var t=this.a
return t.length===0?"Error":"Error: "+t}}
A.te.prototype={
"["(a){return"Throw of null ('"+(this.a===null?"null":"undefined")+"' from JavaScript)"}}
A.Tp.prototype={
"["(a){var t=this.constructor,s=t==null?null:t.name
return"Closure '"+A.NQ(s==null?"unknown":s)+"'"},
$iEH:1,
gKu(){return this},
$C:"$1",
$R:1,
$D:null}
A.Ay.prototype={$C:"$0",$R:0}
A.E1.prototype={$C:"$2",$R:2}
A.lc.prototype={}
A.zx.prototype={
"["(a){var t=this.$static_name
if(t==null)return"Closure of unknown static method"
return"Closure '"+A.NQ(t)+"'"}}
A.jy.prototype={
DN(a,b){if(b==null)return!1
if(this===b)return!0
if(!(b instanceof A.jy))return!1
return this.$_target===b.$_target&&this.a===b.a},
giO(a){return(A.CU(this.a)^A.eQ(this.$_target))>>>0},
"["(a){return"Closure '"+this.$_name+"' of "+("Instance of '"+A.lh(this.a)+"'")}}
A.Eq.prototype={
"["(a){return"RuntimeError: "+this.a}}
A.N5.prototype={
gB(a){return this.a},
gl0(a){return this.a===0},
gvc(){return new A.Gp(this,A.Lh(this).C("Gp<1>"))},
gPu(){return new A.C5(this,A.Lh(this).C("C5<1,2>"))},
NZ(a){var t,s
if(typeof a=="string"){t=this.b
if(t==null)return!1
return t[a]!=null}else if(typeof a=="number"&&(a&0x3fffffff)===a){s=this.c
if(s==null)return!1
return s[a]!=null}else return this.CX(a)},
CX(a){var t=this.d
if(t==null)return!1
return this.H(this.W(t,a),a)>=0},
FV(a,b){A.Lh(this).C("T8<1,2>").a(b).L(0,new A.ew(this))},
q(a,b){var t,s,r,q,p=null
if(typeof b=="string"){t=this.b
if(t==null)return p
s=t[b]
r=s==null?p:s.b
return r}else if(typeof b=="number"&&(b&0x3fffffff)===b){q=this.c
if(q==null)return p
s=q[b]
r=s==null?p:s.b
return r}else return this.X(b)},
X(a){var t,s,r=this.d
if(r==null)return null
t=this.W(r,a)
s=this.H(t,a)
if(s<0)return null
return t[s].b},
Y(a,b,c){var t,s,r=this,q=A.Lh(r)
q.c.a(b)
q.y[1].a(c)
if(typeof b=="string"){t=r.b
r.u9(t==null?r.b=r.zK():t,b,c)}else if(typeof b=="number"&&(b&0x3fffffff)===b){s=r.c
r.u9(s==null?r.c=r.zK():s,b,c)}else r.xw(b,c)},
xw(a,b){var t,s,r,q,p=this,o=A.Lh(p)
o.c.a(a)
o.y[1].a(b)
t=p.d
if(t==null)t=p.d=p.zK()
s=p.xi(a)
r=t[s]
if(r==null)t[s]=[p.x4(a,b)]
else{q=p.H(r,a)
if(q>=0)r[q].b=b
else r.push(p.x4(a,b))}},
Rz(a,b){var t=this.H4(this.b,b)
return t},
V1(a){var t=this
if(t.a>0){t.b=t.c=t.d=t.e=t.f=null
t.a=0
t.S()}},
L(a,b){var t,s,r=this
A.Lh(r).C("~(1,2)").a(b)
t=r.e
s=r.r
while(t!=null){b.$2(t.a,t.b)
if(s!==r.r)throw A.J(A.a4(r))
t=t.c}},
u9(a,b,c){var t,s=A.Lh(this)
s.c.a(b)
s.y[1].a(c)
t=a[b]
if(t==null)a[b]=this.x4(b,c)
else t.b=c},
H4(a,b){var t
if(a==null)return null
t=a[b]
if(t==null)return null
this.GS(t)
delete a[b]
return t.b},
S(){this.r=this.r+1&1073741823},
x4(a,b){var t=this,s=A.Lh(t),r=new A.vh(s.c.a(a),s.y[1].a(b))
if(t.e==null)t.e=t.f=r
else{s=t.f
s.toString
r.d=s
t.f=s.c=r}++t.a
t.S()
return r},
GS(a){var t=this,s=a.d,r=a.c
if(s==null)t.e=r
else s.c=r
if(r==null)t.f=s
else r.d=s;--t.a
t.S()},
xi(a){return J.Nu(a)&1073741823},
W(a,b){return a[this.xi(b)]},
H(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.cf(a[s].a,b))return s
return-1},
"["(a){return A.nO(this)},
zK(){var t=Object.create(null)
t["<non-identifier-key>"]=t
delete t["<non-identifier-key>"]
return t},
$iFo:1}
A.ew.prototype={
$2(a,b){var t=this.a,s=A.Lh(t)
t.Y(0,s.c.a(a),s.y[1].a(b))},
$S(){return A.Lh(this.a).C("~(1,2)")}}
A.vh.prototype={}
A.Gp.prototype={
gB(a){return this.a.a},
gl0(a){return this.a.a===0},
gkz(a){var t=this.a
return new A.N6(t,t.r,t.e,this.$ti.C("N6<1>"))}}
A.N6.prototype={
gl(){return this.d},
G(){var t,s=this,r=s.a
if(s.b!==r.r)throw A.J(A.a4(r))
t=s.c
if(t==null){s.d=null
return!1}else{s.d=t.a
s.c=t.c
return!0}},
$iAn:1}
A.C5.prototype={
gB(a){return this.a.a},
gl0(a){return this.a.a===0},
gkz(a){var t=this.a
return new A.HQ(t,t.r,t.e,this.$ti.C("HQ<1,2>"))}}
A.HQ.prototype={
gl(){var t=this.d
t.toString
return t},
G(){var t,s=this,r=s.a
if(s.b!==r.r)throw A.J(A.a4(r))
t=s.c
if(t==null){s.d=null
return!1}else{s.d=new A.N3(t.a,t.b,s.$ti.C("N3<1,2>"))
s.c=t.c
return!0}},
$iAn:1}
A.dC.prototype={
$1(a){return this.a(a)},
$S:1}
A.wN.prototype={
$2(a,b){return this.a(a,b)},
$S:4}
A.VX.prototype={
$1(a){return this.a(A.B(a))},
$S:5}
A.S5.prototype={
"["(a){return this.k(!1)},
k(a){var t,s,r,q,p,o=this.D(),n=this.n(),m=(a?"Record ":"")+"("
for(t=o.length,s="",r=0;r<t;++r,s=", "){m+=s
q=o[r]
if(typeof q=="string")m=m+q+": "
if(!(r<n.length))return A.n(n,r)
p=n[r]
m=a?m+A.ik(p):m+A.E(p)}m+=")"
return m.charCodeAt(0)==0?m:m},
D(){var t,s=this.$s
while($.lb.length<=s)B.Nm.i($.lb,null)
t=$.lb[s]
if(t==null){t=this.t()
B.Nm.Y($.lb,s,t)}return t},
t(){var t,s,r,q=this.$r,p=q.indexOf("("),o=q.substring(1,p),n=q.substring(p),m=n==="()"?0:n.replace(/[^,]/g,"").length+1,l=A.QI(new Array(m),u.f)
for(t=0;t<m;++t)l[t]=t
if(o!==""){s=o.split(",")
t=s.length
for(r=m;t>0;){--r;--t
B.Nm.Y(l,r,s[t])}}l=A.PW(l,!1,u.K)
l.$flags=3
return l}}
A.P0.prototype={
n(){return[this.a,this.b]},
DN(a,b){if(b==null)return!1
return b instanceof A.P0&&this.$s===b.$s&&J.cf(this.a,b.a)&&J.cf(this.b,b.b)},
giO(a){return A.f5(this.$s,this.a,this.b,B.zt)}}
A.w4.prototype={
n(){return[this.a,this.b,this.c]},
DN(a,b){var t=this
if(b==null)return!1
return b instanceof A.w4&&t.$s===b.$s&&J.cf(t.a,b.a)&&J.cf(t.b,b.b)&&J.cf(t.c,b.c)},
giO(a){var t=this
return A.f5(t.$s,t.a,t.b,t.c)}}
A.VR.prototype={
"["(a){return"RegExp/"+this.a+"/"+this.b.flags},
gHc(){var t=this,s=t.c
if(s!=null)return s
s=t.b
return t.c=A.v4(t.a,s.multiline,!s.ignoreCase,s.unicode,s.dotAll,"g")},
ej(a){var t=this.b.exec(a)
if(t==null)return null
return new A.EK(t)},
UZ(a,b){var t,s=this.gHc()
if(s==null)s=A.Ti(s)
s.lastIndex=b
t=s.exec(a)
if(t==null)return null
return new A.EK(t)},
$ivX:1,
$iwL:1}
A.EK.prototype={
geX(){var t=this.b
return t.index+t[0].length},
q(a,b){var t
A.IZ(b)
t=this.b
if(!(b<t.length))return A.n(t,b)
return t[b]},
$iib:1}
A.Pb.prototype={
gl(){var t=this.d
return t==null?u.a0.a(t):t},
G(){var t,s,r,q,p,o,n=this,m=n.b
if(m==null)return!1
t=n.c
s=m.length
if(t<=s){r=n.a
q=r.UZ(m,t)
if(q!=null){n.d=q
p=q.geX()
if(q.b.index===p){t=!1
if(r.b.unicode){r=n.c
o=r+1
if(o<s){if(!(r>=0&&r<s))return A.n(m,r)
r=m.charCodeAt(r)
if(r>=55296&&r<=56319){if(!(o>=0))return A.n(m,o)
t=m.charCodeAt(o)
t=t>=56320&&t<=57343}}}p=(t?p+1:p)+1}n.c=p
return!0}}n.b=n.d=null
return!1},
$iAn:1}
A.eH.prototype={}
A.b0.prototype={
gB(a){return a.length},
$iXj:1}
A.DV.prototype={
Y(a,b,c){A.IZ(b)
A.IZ(c)
a.$flags&2&&A.cW(a)
A.od(b,a,a.length)
a[b]=c},
YW(a,b,c,d,e){u.r.a(d)
a.$flags&2&&A.cW(a,5)
this.M2(a,b,c,d,e)},
vg(a,b,c,d){return this.YW(a,b,c,d,0)},
$ibQ:1,
$icX:1,
$izM:1}
A.V6.prototype={
gbx(a){return B.iY},
gB(a){return a.length},
q(a,b){A.IZ(b)
A.od(b,a,a.length)
return a[b]},
$iy5:1,
$in6:1}
A.WB.prototype={}
A.ZG.prototype={}
A.Jc.prototype={
C(a){return A.cE(v.typeUniverse,this,a)},
m(a){return A.v5(v.typeUniverse,this,a)}}
A.ET.prototype={}
A.lY.prototype={
"["(a){return A.d(this.a,null)}}
A.kS.prototype={
"["(a){return this.a}}
A.i.prototype={}
A.GV.prototype={
gl(){var t=this.b
return t==null?this.$ti.c.a(t):t},
zI(a,b){var t,s,r
a=A.IZ(a)
b=b
t=this.a
for(;;)try{s=t(this,a,b)
return s}catch(r){b=r
a=1}},
G(){var t,s,r,q,p=this,o=null,n=0
for(;;){t=p.d
if(t!=null)try{if(t.G()){p.b=t.gl()
return!0}else p.d=null}catch(s){o=s
n=1
p.d=null}r=p.zI(n,o)
if(1===r)return!0
if(0===r){p.b=null
q=p.e
if(q==null||q.length===0){p.a=A.y7
return!1}if(0>=q.length)return A.n(q,-1)
p.a=q.pop()
n=0
o=null
continue}if(2===r){n=0
o=null
continue}if(3===r){o=p.c
p.c=null
q=p.e
if(q==null||q.length===0){p.b=null
p.a=A.y7
throw o
return!1}if(0>=q.length)return A.n(q,-1)
p.a=q.pop()
n=1
continue}throw A.J(A.PV("sync*"))}return!1},
eH(a){var t,s,r=this
if(a instanceof A.q4){t=a.a()
s=r.e
if(s==null)s=r.e=[]
B.Nm.i(s,r.a)
r.a=t
return 2}else{r.d=J.I(a)
return 2}},
$iAn:1}
A.q4.prototype={
gkz(a){return new A.GV(this.a(),this.$ti.C("GV<1>"))}}
A.D0.prototype={
gkz(a){var t=this,s=new A.GE(t,t.r,A.Lh(t).C("GE<1>"))
s.c=t.e
return s},
gB(a){return this.a},
gl0(a){return this.a===0},
gM(a){return this.a!==0},
tg(a,b){var t,s
if(typeof b=="string"&&b!=="__proto__"){t=this.b
if(t==null)return!1
return u.g.a(t[b])!=null}else if(typeof b=="number"&&(b&1073741823)===b){s=this.c
if(s==null)return!1
return u.g.a(s[b])!=null}else return this.PR(b)},
PR(a){var t=this.d
if(t==null)return!1
return this.DF(t[this.rk(a)],a)>=0},
i(a,b){var t,s,r=this
A.Lh(r).c.a(b)
if(typeof b=="string"&&b!=="__proto__"){t=r.b
return r.cW(t==null?r.b=A.T2():t,b)}else if(typeof b=="number"&&(b&1073741823)===b){s=r.c
return r.cW(s==null?r.c=A.T2():s,b)}else return r.B7(b)},
B7(a){var t,s,r,q=this
A.Lh(q).c.a(a)
t=q.d
if(t==null)t=q.d=A.T2()
s=q.rk(a)
r=t[s]
if(r==null)t[s]=[q.dg(a)]
else{if(q.DF(r,a)>=0)return!1
r.push(q.dg(a))}return!0},
cW(a,b){A.Lh(this).c.a(b)
if(u.g.a(a[b])!=null)return!1
a[b]=this.dg(b)
return!0},
dg(a){var t=this,s=new A.bn(A.Lh(t).c.a(a))
if(t.e==null)t.e=t.f=s
else t.f=t.f.b=s;++t.a
t.r=t.r+1&1073741823
return s},
rk(a){return J.Nu(a)&1073741823},
DF(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.cf(a[s].a,b))return s
return-1}}
A.bn.prototype={}
A.GE.prototype={
gl(){var t=this.d
return t==null?this.$ti.c.a(t):t},
G(){var t=this,s=t.c,r=t.a
if(t.b!==r.r)throw A.J(A.a4(r))
else if(s==null){t.d=null
return!1}else{t.d=t.$ti.C("1?").a(s.a)
t.c=s.b
return!0}},
$iAn:1}
A.ar.prototype={
gkz(a){return new A.a7(a,this.gB(a),A.zK(a).C("a7<ar.E>"))},
F(a,b){return this.q(a,b)},
gl0(a){return this.gB(a)===0},
gM(a){return!this.gl0(a)},
Vr(a,b){var t,s
A.zK(a).C("a2(ar.E)").a(b)
t=this.gB(a)
for(s=0;s<t;++s){if(b.$1(this.q(a,s)))return!0
if(t!==this.gB(a))throw A.J(A.a4(a))}return!1},
ev(a,b){var t=A.zK(a)
return new A.oi(a,t.C("a2(ar.E)").a(b),t.C("oi<ar.E>"))},
E2(a,b,c){var t=A.zK(a)
return new A.A8(a,t.m(c).C("1(ar.E)").a(b),t.C("@<ar.E>").m(c).C("A8<1,2>"))},
eR(a,b){return A.j5(a,b,null,A.zK(a).C("ar.E"))},
i(a,b){var t
A.zK(a).C("ar.E").a(b)
t=this.gB(a)
this.sB(a,t+1)
this.Y(a,t,b)},
Nk(a,b){this.bG(a,A.zK(a).C("a2(ar.E)").a(b),!1)},
bG(a,b,c){var t,s,r,q,p=this,o=A.zK(a)
o.C("a2(ar.E)").a(b)
t=A.QI([],o.C("jd<ar.E>"))
s=p.gB(a)
for(r=0;r<s;++r){q=p.q(a,r)
if(J.cf(b.$1(q),!1))B.Nm.i(t,q)
if(s!==p.gB(a))throw A.J(A.a4(a))}if(t.length!==p.gB(a)){p.vg(a,0,t.length,t)
p.sB(a,t.length)}},
dr(a,b){return new A.jV(a,A.zK(a).C("@<ar.E>").m(b).C("jV<1,2>"))},
Bz(a,b){var t=A.zK(a)
t.C("zM<ar.E>").a(b)
t=A.ev(a,t.C("ar.E"))
B.Nm.FV(t,b)
return t},
YW(a,b,c,d,e){var t,s,r,q,p
A.zK(a).C("cX<ar.E>").a(d)
A.jB(b,c,this.gB(a))
t=c-b
if(t===0)return
A.k1(e,"skipCount")
if(u.j.b(d)){s=e
r=d}else{r=J.A5(d,e).tt(0,!1)
s=0}if(s+t>r.length)throw A.J(A.aD())
if(s<b)for(q=t-1;q>=0;--q){p=s+q
if(!(p<r.length))return A.n(r,p)
this.Y(a,b+q,r[p])}else for(q=0;q<t;++q){p=s+q
if(!(p<r.length))return A.n(r,p)
this.Y(a,b+q,r[p])}},
vg(a,b,c,d){return this.YW(a,b,c,d,0)},
aT(a,b){var t
A.zK(a).C("a2(ar.E)").a(b)
for(t=0;t<this.gB(a);++t)if(b.$1(this.q(a,t)))return t
return-1},
gJS(a){return new A.iK(a,A.zK(a).C("iK<ar.E>"))},
"["(a){return A.tA(a,"[","]")}}
A.il.prototype={
L(a,b){var t,s,r,q=A.Lh(this)
q.C("~(il.K,il.V)").a(b)
for(t=this.gvc(),t=t.gkz(t),q=q.C("il.V");t.G();){s=t.gl()
r=this.q(0,s)
b.$2(s,r==null?q.a(r):r)}},
FV(a,b){A.Lh(this).C("T8<il.K,il.V>").a(b).L(0,new A.UB(this))},
gPu(){return this.gvc().E2(0,new A.mb(this),A.Lh(this).C("N3<il.K,il.V>"))},
eh(a,b,c,d){var t,s,r,q,p,o=A.Lh(this)
o.m(c).m(d).C("N3<1,2>(il.K,il.V)").a(b)
t=A.Fl(c,d)
for(s=this.gvc(),s=s.gkz(s),o=o.C("il.V");s.G();){r=s.gl()
q=this.q(0,r)
p=b.$2(r,q==null?o.a(q):q)
t.Y(0,p.a,p.b)}return t},
ZD(a){var t,s,r
A.Lh(this).C("cX<N3<il.K,il.V>>").a(a)
for(t=a.$ti,s=new A.a7(a,a.gB(0),t.C("a7<aL.E>")),t=t.C("aL.E");s.G();){r=s.d
if(r==null)r=t.a(r)
this.Y(0,r.a,r.b)}},
gB(a){var t=this.gvc()
return t.gB(t)},
gl0(a){var t=this.gvc()
return t.gl0(t)},
"["(a){return A.nO(this)},
$iT8:1}
A.UB.prototype={
$2(a,b){var t=this.a,s=A.Lh(t)
t.Y(0,s.C("il.K").a(a),s.C("il.V").a(b))},
$S(){return A.Lh(this.a).C("~(il.K,il.V)")}}
A.mb.prototype={
$1(a){var t=this.a,s=A.Lh(t)
s.C("il.K").a(a)
t=t.q(0,a)
if(t==null)t=s.C("il.V").a(t)
return new A.N3(a,t,s.C("N3<il.K,il.V>"))},
$S(){return A.Lh(this.a).C("N3<il.K,il.V>(il.K)")}}
A.ra.prototype={
$2(a,b){var t,s=this.a
if(!s.a)this.b.a+=", "
s.a=!1
s=this.b
t=A.E(a)
s.a=(s.a+=t)+": "
t=A.E(b)
s.a+=t},
$S:2}
A.Vj.prototype={
gl0(a){return this.gB(this)===0},
gM(a){return this.gB(this)!==0},
FV(a,b){var t
A.Lh(this).C("cX<1>").a(b)
for(t=b.gkz(b);t.G();)this.i(0,t.gl())},
"["(a){return A.tA(this,"{","}")},
eR(a,b){return A.bK(this,b,A.Lh(this).c)},
F(a,b){var t,s
A.k1(b,"index")
t=this.gkz(this)
for(s=b;t.G();){if(s===0)return t.gl();--s}throw A.J(A.xF(b,b-s,this,"index"))},
$ibQ:1,
$icX:1}
A.Xv.prototype={}
A.uw.prototype={
q(a,b){var t,s=this.b
if(s==null)return this.c.q(0,b)
else if(typeof b!="string")return null
else{t=s[b]
return typeof t=="undefined"?this.fb(b):t}},
gB(a){return this.b==null?this.c.a:this.Cf().length},
gl0(a){return this.gB(0)===0},
gvc(){if(this.b==null){var t=this.c
return new A.Gp(t,A.Lh(t).C("Gp<1>"))}return new A.i8(this)},
Y(a,b,c){var t,s,r=this
A.B(b)
if(r.b==null)r.c.Y(0,b,c)
else if(r.NZ(b)){t=r.b
t[b]=c
s=r.a
if(s==null?t!=null:s!==t)s[b]=null}else r.XK().Y(0,b,c)},
FV(a,b){u.P.a(b).L(0,new A.E5(this))},
NZ(a){if(this.b==null)return this.c.NZ(a)
return Object.prototype.hasOwnProperty.call(this.a,a)},
Rz(a,b){if(this.b!=null&&!this.NZ(b))return null
return this.XK().Rz(0,b)},
L(a,b){var t,s,r,q,p=this
u.cQ.a(b)
if(p.b==null)return p.c.L(0,b)
t=p.Cf()
for(s=0;s<t.length;++s){r=t[s]
q=p.b[r]
if(typeof q=="undefined"){q=A.Qe(p.a[r])
p.b[r]=q}b.$2(r,q)
if(t!==p.c)throw A.J(A.a4(p))}},
Cf(){var t=u.aL.a(this.c)
if(t==null)t=this.c=A.QI(Object.keys(this.a),u.s)
return t},
XK(){var t,s,r,q,p,o=this
if(o.b==null)return o.c
t=A.Fl(u.N,u.z)
s=o.Cf()
for(r=0;q=s.length,r<q;++r){p=s[r]
t.Y(0,p,o.q(0,p))}if(q===0)B.Nm.i(s,"")
else B.Nm.V1(s)
o.a=o.b=null
return o.c=t},
fb(a){var t
if(!Object.prototype.hasOwnProperty.call(this.a,a))return null
t=A.Qe(this.a[a])
return this.b[a]=t}}
A.E5.prototype={
$2(a,b){this.a.Y(0,A.B(a),b)},
$S:6}
A.i8.prototype={
gB(a){return this.a.gB(0)},
F(a,b){var t=this.a
if(t.b==null)t=t.gvc().F(0,b)
else{t=t.Cf()
if(!(b>=0&&b<t.length))return A.n(t,b)
t=t[b]}return t},
gkz(a){var t=this.a
if(t.b==null){t=t.gvc()
t=t.gkz(t)}else{t=t.Cf()
t=new J.m1(t,t.length,A.t6(t).C("m1<1>"))}return t}}
A.Uk.prototype={}
A.zF.prototype={}
A.Ud.prototype={
"["(a){var t=A.h(this.a)
return(this.b!=null?"Converting object to an encodable object failed:":"Converting object did not return an encodable object:")+" "+t}}
A.K8.prototype={
"["(a){return"Cyclic error in JSON stringify"}}
A.by.prototype={
p(a,b){var t=A.BS(a,this.gHe().a)
return t},
O(a,b){var t=A.uX(a,this.gh().b,null)
return t},
gh(){return B.nX},
gHe(){return B.A3}}
A.oj.prototype={}
A.Mx.prototype={}
A.Sh.prototype={
v(a){var t,s,r,q,p,o,n=a.length
for(t=this.c,s=0,r=0;r<n;++r){q=a.charCodeAt(r)
if(q>92){if(q>=55296){p=q&64512
if(p===55296){o=r+1
o=!(o<n&&(a.charCodeAt(o)&64512)===56320)}else o=!1
if(!o)if(p===56320){p=r-1
p=!(p>=0&&(a.charCodeAt(p)&64512)===55296)}else p=!1
else p=!0
if(p){if(r>s)t.a+=B.xB.Nj(a,s,r)
s=r+1
p=A.Lw(92)
t.a+=p
p=A.Lw(117)
t.a+=p
p=A.Lw(100)
t.a+=p
p=q>>>8&15
p=A.Lw(p<10?48+p:87+p)
t.a+=p
p=q>>>4&15
p=A.Lw(p<10?48+p:87+p)
t.a+=p
p=q&15
p=A.Lw(p<10?48+p:87+p)
t.a+=p}}continue}if(q<32){if(r>s)t.a+=B.xB.Nj(a,s,r)
s=r+1
p=A.Lw(92)
t.a+=p
switch(q){case 8:p=A.Lw(98)
t.a+=p
break
case 9:p=A.Lw(116)
t.a+=p
break
case 10:p=A.Lw(110)
t.a+=p
break
case 12:p=A.Lw(102)
t.a+=p
break
case 13:p=A.Lw(114)
t.a+=p
break
default:p=A.Lw(117)
t.a+=p
p=A.Lw(48)
t.a=(t.a+=p)+p
p=q>>>4&15
p=A.Lw(p<10?48+p:87+p)
t.a+=p
p=q&15
p=A.Lw(p<10?48+p:87+p)
t.a+=p
break}}else if(q===34||q===92){if(r>s)t.a+=B.xB.Nj(a,s,r)
s=r+1
p=A.Lw(92)
t.a+=p
p=A.Lw(q)
t.a+=p}}if(s===0)t.a+=a
else if(s<n)t.a+=B.xB.Nj(a,s,n)},
I(a){var t,s,r,q
for(t=this.a,s=t.length,r=0;r<s;++r){q=t[r]
if(a==null?q==null:a===q)throw A.J(new A.K8(a,null))}B.Nm.i(t,a)},
J(a){var t,s,r,q,p=this
if(p.V(a))return
p.I(a)
try{t=p.b.$1(a)
if(!p.V(t)){r=A.Gy(a,null,p.gK())
throw A.J(r)}r=p.a
if(0>=r.length)return A.n(r,-1)
r.pop()}catch(q){s=A.Ru(q)
r=A.Gy(a,s,p.gK())
throw A.J(r)}},
V(a){var t,s,r=this
if(typeof a=="number"){if(!isFinite(a))return!1
r.c.a+=B.CD["["](a)
return!0}else if(a===!0){r.c.a+="true"
return!0}else if(a===!1){r.c.a+="false"
return!0}else if(a==null){r.c.a+="null"
return!0}else if(typeof a=="string"){t=r.c
t.a+='"'
r.v(a)
t.a+='"'
return!0}else if(u.j.b(a)){r.I(a)
r.T(a)
t=r.a
if(0>=t.length)return A.n(t,-1)
t.pop()
return!0}else if(u.G.b(a)){r.I(a)
s=r.jw(a)
t=r.a
if(0>=t.length)return A.n(t,-1)
t.pop()
return s}else return!1},
T(a){var t,s,r=this.c
r.a+="["
t=J.w1(a)
if(t.gM(a)){this.J(t.q(a,0))
for(s=1;s<t.gB(a);++s){r.a+=","
this.J(t.q(a,s))}}r.a+="]"},
jw(a){var t,s,r,q,p,o,n=this,m={}
if(a.gl0(a)){n.c.a+="{}"
return!0}t=a.gB(a)*2
s=A.O8(t,null,!1,u.X)
r=m.a=0
m.b=!0
a.L(0,new A.ti(m,s))
if(!m.b)return!1
q=n.c
q.a+="{"
for(p='"';r<t;r+=2,p=',"'){q.a+=p
n.v(A.B(s[r]))
q.a+='":'
o=r+1
if(!(o<t))return A.n(s,o)
n.J(s[o])}q.a+="}"
return!0}}
A.ti.prototype={
$2(a,b){var t,s
if(typeof a!="string")this.a.b=!1
t=this.b
s=this.a
B.Nm.Y(t,s.a++,a)
B.Nm.Y(t,s.a++,b)},
$S:2}
A.Gs.prototype={
gK(){var t=this.c.a
return t.charCodeAt(0)==0?t:t}}
A.E3.prototype={
WJ(a){var t,s,r,q,p=a.length,o=A.jB(0,null,p)
if(o===0)return new Uint8Array(0)
t=o*3
s=new Uint8Array(t)
r=new A.Rw(s)
if(r.Gx(a,0,o)!==o){q=o-1
if(!(q>=0&&q<p))return A.n(a,q)
r.RO()}return new Uint8Array(s.subarray(0,A.rM(0,r.b,t)))}}
A.Rw.prototype={
RO(){var t,s=this,r=s.c,q=s.b,p=s.b=q+1
r.$flags&2&&A.cW(r)
t=r.length
if(!(q<t))return A.n(r,q)
r[q]=239
q=s.b=p+1
if(!(p<t))return A.n(r,p)
r[p]=191
s.b=q+1
if(!(q<t))return A.n(r,q)
r[q]=189},
O6(a,b){var t,s,r,q,p,o=this
if((b&64512)===56320){t=65536+((a&1023)<<10)|b&1023
s=o.c
r=o.b
q=o.b=r+1
s.$flags&2&&A.cW(s)
p=s.length
if(!(r<p))return A.n(s,r)
s[r]=t>>>18|240
r=o.b=q+1
if(!(q<p))return A.n(s,q)
s[q]=t>>>12&63|128
q=o.b=r+1
if(!(r<p))return A.n(s,r)
s[r]=t>>>6&63|128
o.b=q+1
if(!(q<p))return A.n(s,q)
s[q]=t&63|128
return!0}else{o.RO()
return!1}},
Gx(a,b,c){var t,s,r,q,p,o,n,m,l=this
if(b!==c){t=c-1
if(!(t>=0&&t<a.length))return A.n(a,t)
t=(a.charCodeAt(t)&64512)===55296}else t=!1
if(t)--c
for(t=l.c,s=t.$flags|0,r=t.length,q=a.length,p=b;p<c;++p){if(!(p<q))return A.n(a,p)
o=a.charCodeAt(p)
if(o<=127){n=l.b
if(n>=r)break
l.b=n+1
s&2&&A.cW(t)
t[n]=o}else{n=o&64512
if(n===55296){if(l.b+4>r)break
n=p+1
if(!(n<q))return A.n(a,n)
if(l.O6(o,a.charCodeAt(n)))p=n}else if(n===56320){if(l.b+3>r)break
l.RO()}else if(o<=2047){n=l.b
m=n+1
if(m>=r)break
l.b=m
s&2&&A.cW(t)
if(!(n<r))return A.n(t,n)
t[n]=o>>>6|192
l.b=m+1
t[m]=o&63|128}else{n=l.b
if(n+2>=r)break
m=l.b=n+1
s&2&&A.cW(t)
if(!(n<r))return A.n(t,n)
t[n]=o>>>12|224
n=l.b=m+1
if(!(m<r))return A.n(t,m)
t[m]=o>>>6&63|128
l.b=n+1
if(!(n<r))return A.n(t,n)
t[n]=o&63|128}}}return p}}
A.D4.prototype={
$0(){var t=this
return A.v(A.q("("+t.a+", "+t.b+", "+t.c+", "+t.d+", "+t.e+", "+t.f+", "+t.r+", "+t.w+")"))},
$S:7}
A.iP.prototype={
DN(a,b){if(b==null)return!1
return b instanceof A.iP&&this.a===b.a&&this.b===b.b&&this.c===b.c},
giO(a){return A.f5(this.a,this.b,B.zt,B.zt)},
QK(a){var t=this.a,s=a.a
if(t>=s)t=t===s&&this.b<a.b
else t=!0
return t},
XC(a){var t=this.a,s=a.a
if(t<=s)t=t===s&&this.b>a.b
else t=!0
return t},
iM(a,b){var t
u.k.a(b)
t=B.jn.iM(this.a,b.a)
if(t!==0)return t
return B.jn.iM(this.b,b.b)},
"["(a){var t=this,s=A.Gq(A.tJ(t)),r=A.h0(A.NS(t)),q=A.h0(A.jA(t)),p=A.h0(A.KL(t)),o=A.h0(A.ch(t)),n=A.h0(A.Jd(t)),m=A.Vx(A.Va(t)),l=t.b,k=l===0?"":A.Vx(l)
l=s+"-"+r
if(t.c)return l+"-"+q+" "+p+":"+o+":"+n+"."+m+k+"Z"
else return l+"-"+q+" "+p+":"+o+":"+n+"."+m+k},
qm(){var t=this,s=A.tJ(t)>=-9999&&A.tJ(t)<=9999?A.Gq(A.tJ(t)):A.Ll(A.tJ(t)),r=A.h0(A.NS(t)),q=A.h0(A.jA(t)),p=A.h0(A.KL(t)),o=A.h0(A.ch(t)),n=A.h0(A.Jd(t)),m=A.Vx(A.Va(t)),l=t.b,k=l===0?"":A.Vx(l)
l=s+"-"+r
if(t.c)return l+"-"+q+"T"+p+":"+o+":"+n+"."+m+k+"Z"
else return l+"-"+q+"T"+p+":"+o+":"+n+"."+m+k},
$ifR:1}
A.MF.prototype={
$1(a){if(a==null)return 0
return A.QA(a)},
$S:3}
A.ZE.prototype={
$1(a){var t,s,r
if(a==null)return 0
for(t=a.length,s=0,r=0;r<6;++r){s*=10
if(r<t){if(!(r<t))return A.n(a,r)
s+=a.charCodeAt(r)^48}}return s},
$S:3}
A.ck.prototype={
"["(a){return this.qS()},
$iq8:1}
A.Ge.prototype={}
A.C6.prototype={
"["(a){var t=this.a
if(t!=null)return"Assertion failed: "+A.h(t)
return"Assertion failed"}}
A.Ez.prototype={}
A.AT.prototype={
gZ(){return"Invalid argument"+(!this.a?"(s)":"")},
gN(){return""},
"["(a){var t=this,s=t.c,r=s==null?"":" ("+s+")",q=t.d,p=q==null?"":": "+A.E(q),o=t.gZ()+r+p
if(!t.a)return o
return o+t.gN()+": "+A.h(t.gE())},
gE(){return this.b}}
A.bJ.prototype={
gE(){return A.cU(this.b)},
gZ(){return"RangeError"},
gN(){var t,s=this.e,r=this.f
if(s==null)t=r!=null?": Not less than or equal to "+A.E(r):""
else if(r==null)t=": Not greater than or equal to "+A.E(s)
else if(r>s)t=": Not in inclusive range "+A.E(s)+".."+A.E(r)
else t=r<s?": Valid value range is empty":": Only valid value is "+A.E(s)
return t}}
A.eY.prototype={
gE(){return A.IZ(this.b)},
gZ(){return"RangeError"},
gN(){if(A.IZ(this.b)<0)return": index must not be negative"
var t=this.f
if(t===0)return": no indices are valid"
return": index should be less than "+t},
gB(a){return this.f}}
A.ub.prototype={
"["(a){return"Unsupported operation: "+this.a}}
A.D.prototype={
"["(a){return"UnimplementedError: "+this.a}}
A.lj.prototype={
"["(a){return"Bad state: "+this.a}}
A.UV.prototype={
"["(a){var t=this.a
if(t==null)return"Concurrent modification during iteration."
return"Concurrent modification during iteration: "+A.h(t)+"."}}
A.k5.prototype={
"["(a){return"Out of Memory"},
$iGe:1}
A.VS.prototype={
"["(a){return"Stack Overflow"},
$iGe:1}
A.CD.prototype={
"["(a){return"Exception: "+this.a}}
A.aE.prototype={
"["(a){var t=this.a,s=""!==t?"FormatException: "+t:"FormatException",r=this.b
if(typeof r=="string"){if(r.length>78)r=B.xB.Nj(r,0,75)+"..."
return s+"\n"+r}else return s}}
A.cX.prototype={
dr(a,b){return A.GJ(this,A.Lh(this).C("cX.E"),b)},
E2(a,b,c){var t=A.Lh(this)
return A.K1(this,t.m(c).C("1(cX.E)").a(b),t.C("cX.E"),c)},
ev(a,b){var t=A.Lh(this)
return new A.oi(this,t.C("a2(cX.E)").a(b),t.C("oi<cX.E>"))},
Vr(a,b){var t
A.Lh(this).C("a2(cX.E)").a(b)
for(t=this.gkz(this);t.G();)if(b.$1(t.gl()))return!0
return!1},
tt(a,b){var t=A.Lh(this).C("cX.E")
if(b)t=A.ev(this,t)
else{t=A.ev(this,t)
t.$flags=1
t=t}return t},
gB(a){var t,s=this.gkz(this)
for(t=0;s.G();)++t
return t},
gl0(a){return!this.gkz(this).G()},
gM(a){return!this.gl0(this)},
eR(a,b){return A.bK(this,b,A.Lh(this).C("cX.E"))},
F(a,b){var t,s
A.k1(b,"index")
t=this.gkz(this)
for(s=b;t.G();){if(s===0)return t.gl();--s}throw A.J(A.xF(b,b-s,this,"index"))},
"["(a){return A.Sd(this,"(",")")}}
A.N3.prototype={
"["(a){return"MapEntry("+A.E(this.a)+": "+A.E(this.b)+")"}}
A.c8.prototype={
giO(a){return A.Mh.prototype.giO.call(this,0)},
"["(a){return"null"}}
A.Mh.prototype={$iMh:1,
DN(a,b){return this===b},
giO(a){return A.eQ(this)},
"["(a){return"Instance of '"+A.lh(this)+"'"},
gbx(a){return A.RW(this)},
toString(){return this["["](this)}}
A.f.prototype={
gB(a){return this.a.length},
"["(a){var t=this.a
return t.charCodeAt(0)==0?t:t},
$iKo:1}
A.uC.prototype={}
A.y1.prototype={
$1(a){return A.Hs(a,1,7)},
$S:8}
A.OT.prototype={
$2(a,b){var t=u.F
return B.jn.iM(t.a(a).c,t.a(b).c)},
$S:9}
A.Cg.prototype={
$1(a){return J.M1(u.bn.a(a),A.HB(),u.N).zV(0,",")},
$S:10}
A.fD.prototype={
$1(a){return A.p8(u.P.a(a).q(0,"pinned"))},
$S:11}
A.EN.prototype={
$1(a){return u.P.a(a).q(0,"id")},
$S:12}
A.m8.prototype={
$1(a){return J.cf(J.x9(a,"pinned"),!0)},
$S:0}
A.qR.prototype={
$1(a){return J.cf(J.x9(a,"id"),this.a.q(0,"id"))},
$S:0}
A.KV.prototype={
$1(a){return J.cf(J.x9(a,"id"),this.a)},
$S:0}
A.Ip.prototype={
$1(a){return J.cf(J.x9(a,"id"),this.a)},
$S:0}
A.cR.prototype={
$1(a){var t
u.Y.a(a)
if(B.xB.iM(a.a,this.a)<=0){t=a.b
t=t==null||B.xB.iM(t,this.b)>0}else t=!1
return t},
$S:13}
A.tv.prototype={
$1(a){A.IZ(a)
return a<1||a>7},
$S:14}
A.tU.prototype={}
A.m9.prototype={
$1(a){u.F.a(a)
return a.b===this.a&&a.d===this.b},
$S:15}
A.pq.prototype={}
A.h4.prototype={
qS(){return"HabitType."+this.b}}
A.w9.prototype={
qS(){return"PeriodType."+this.b}}
A.ov.prototype={
qS(){return"ThresholdMode."+this.b}}
A.Rl.prototype={
qS(){return"XingzhiThemePreference."+this.b}}
A.Td.prototype={
qS(){return"AppTab."+this.b}}
A.th.prototype={
P(){return A.EF(["start",this.a,"end",this.b],u.N,u.u)}}
A.ae.prototype={}
A.L2.prototype={}
A.Md.prototype={}
A.Tv.prototype={}
A.TK.prototype={}
A.tK.prototype={
$1(a){var t
u.O.a(a)
t=!1
if(a.a!=null)if(a.c===B.ik)if(a.d===B.YI)if(a.z==null){t=new A.iP(A.tG(a.at,0,!1),0,!1)
t=!A.Gg(A.tJ(t),A.NS(t),A.jA(t)).XC(this.a)}return t},
$S:16}
A.N4.prototype={}
A.xU.prototype={}
A.at.prototype={
gkg(){var t=this.a
if(t===0)return null
return B.CD.zQ(this.b*100/t)},
gow(){var t=this.c
if(t===0)return null
return B.CD.zQ(this.d*100/t)}}
A.WK.prototype={
rR(a,a0,a1){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=this,c=u.S,b=A.Fl(c,u.d0)
for(t=a.length,s=u.W,r=0;r<a.length;a.length===t||(0,A.lk)(a),++r){q=a[r]
p=q.b
o=b.q(0,p)
if(o==null){o=A.QI([],s)
b.Y(0,p,o)
p=o}else p=o
B.Nm.i(p,q)}n=A.Fl(u.i,u.k)
for(t=a0.length,s=d.a,p=u.s,o=u.N,m=d.b,r=0;r<a0.length;a0.length===t||(0,A.lk)(a0),++r){l=a0[r]
k=b.q(0,l.a)
if(k==null)k=B.dn
j=A.QI([],p)
i=new A.iP(A.tG(l.at,0,!1),0,!1)
i=A.Gg(A.tJ(i),A.NS(i),A.jA(i))
h=new A.ZT(l,i,A.UL(l),j,A.Fl(o,c))
h.rR(l,k,s)
B.Nm.i(m,h)
k=l.d
g=n.q(0,k)
j=!0
if(g!=null){f=i.a
e=g.a
if(f>=e)j=f===e&&i.b<g.b}if(j)n.Y(0,k,i)}B.Nm.GT(m,new A.u5())
n.L(0,new A.GR(d))
c=u.bI.a(A.qE(a))
d.d!==$&&A.SQ()
d.d=c},
nN(){var t,s,r,q,p,o,n,m,l=this.b,k=A.t6(l),j=k.C("oi<1>"),i=A.ev(new A.oi(l,k.C("a2(1)").a(new A.VO()),j),j.C("cX.E"))
if(i.length===0)return 0
l=this.c.q(0,B.YI)
l=l==null?null:J.LC(l)
l=J.I(l==null?B.xD:l)
k=this.a
j=k.a
t=k.b
k=k.c
s=0
while(l.G()){r=l.gl()
p=i.length
o=!1
n=0
for(;;){if(!(n<i.length)){q=!0
break}A:{m=i[n]
if(!m.BK(r))break A
if(!m.V2(r)){o=!0
q=!1
break}o=!0}i.length===p||(0,A.lk)(i);++n}if(!q){p=r.a
p=!(p.a===j&&p.b===t&&p.c===k)}else p=!1
if(p)break
if(o&&q)++s}return s},
CS(b1,b2){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2=this,a3=a2.a,a4=b1.XC(a3)?a3:A.Gg(A.tJ(b1),A.NS(b1),A.jA(b1)),a5=A.Gg(A.tJ(b2),A.NS(b2),A.jA(b2)),a6=A.DA(a5)+"-"+B.xB.YX(B.jn["["](A.jA(a5)),2,"0"),a7=A.DA(a4)+"-"+B.xB.YX(B.jn["["](A.jA(a4)),2,"0"),a8=a2.c,a9=a8.eh(0,new A.HV(a2,a5,a4),u.i,u.C),b0=A.QI([],u.B)
for(t=a2.b,s=t.length,r=a4.a,q=a5.a,p=r>=q,q=r===q,r=a4.b<a5.b,o=0,n=0,m=0,l=0,k=0,j=0,i=0;i<t.length;t.length===s||(0,A.lk)(t),++i){h=t[i]
g=h.a
f=h.f
e=!1
if(f!=null){if(f===a6)d=0
else d=f<a6?-1:1
if(d>=0){if(f===a7)e=0
else e=f<a7?-1:1
e=e<=0}}c=e?1:0
if(p)e=q&&r
else e=!0
b=e?0:h.pa(a7,!0)-h.mZ(a6)
j+=b
k+=c
e=g.d
d=a9.q(0,e)
d.toString
d=J.I(d)
a=0
a0=0
while(d.G()){a1=d.gl()
if(!h.BK(a1))continue;++a
if(h.V2(a1))++a0}if(g.c===B.ik){o+=a
n+=a0}else{m+=a
l+=a0}d=h.r
if(d==null){e=a8.q(0,e)
e.toString
e=h.r=h.UG(e,a3)}else e=d
B.Nm.i(b0,new A.xU(g,a,a0,b,c,e))}return new A.at(o,n,m,l,j,k,b0)}}
A.u5.prototype={
$2(a,b){var t,s=u.h,r=s.a(a).a
s=s.a(b).a
t=B.xB.iM(r.b,s.b)
if(t!==0)s=t
else{r=r.a
if(r==null)r=0
s=s.a
s=B.jn.iM(r,s==null?0:s)}return s},
$S:17}
A.GR.prototype={
$2(a,b){var t,s
u.i.a(a)
t=this.a
s=A.Bn(a,u.k.a(b),t.a)
s=A.ev(s,s.$ti.C("cX.E"))
t.c.Y(0,a,s)},
$S:18}
A.VO.prototype={
$1(a){var t=u.h.a(a).a
return t.c===B.ik&&t.d===B.YI&&t.z==null},
$S:19}
A.HV.prototype={
$2(a,b){var t
u.i.a(a)
t=J.Z3(u.C.a(b),new A.ci(this.a,this.b,this.c))
t=A.ev(t,t.$ti.C("cX.E"))
return new A.N3(a,t,u.cp)},
$S:20}
A.ci.prototype={
$1(a){var t=u.bQ.a(a).c
return!t.QK(this.b)&&!t.XC(this.c)&&t.QK(this.a.a)},
$S:21}
A.ZT.prototype={
rR(a,b,c){var t,s,r,q,p,o,n,m,l,k,j,i=this,h=i.b,g=A.DA(h)+"-"+B.xB.YX(B.jn["["](A.jA(h)),2,"0")
h=i.c
h=h!=null&&h.QK(c)?h:c
t=A.DA(h)+"-"+B.xB.YX(B.jn["["](A.jA(h)),2,"0")
s=A.QI([],u.s)
for(h=b.length,r=i.e,q=i.a,p=q.d===B.Nc,o=i.d,n=0;n<b.length;b.length===h||(0,A.lk)(b),++n){m=b[n]
l=m.f
if(l==null){k=A.nv(m)
l=B.xB.YX(B.jn["["](A.tJ(k)),4,"0")+"-"+B.xB.YX(B.jn["["](A.NS(k)),2,"0")+"-"+B.xB.YX(B.jn["["](A.jA(k)),2,"0")}if(l===g)k=0
else k=l<g?-1:1
if(k>=0){if(l===t)k=0
else k=l<t?-1:1
k=k>0}else k=!0
if(k)continue
B.Nm.i(o,l)
if(p&&m.d==="once")B.Nm.i(s,l)
k=m.d
j=r.q(0,k)
r.Y(0,k,(j==null?0:j)+1)}B.Nm.Jd(o)
h=!1
if(p)if(q.c===B.ik){h=s.length
r=q.e
h=h>=(r<1?1:r)}if(h){if(!(s.length===o.length)){B.Nm.Jd(s)
o=s}h=q.e
h=(h<1?1:h)-1
if(!(h<o.length))return A.n(o,h)
i.f=o[h]}},
pa(a,b){var t,s,r,q,p,o=this.d,n=o.length
for(t=n,s=0;s<t;){r=B.jn.BU(s+t,2)
if(!(r<n))return A.n(o,r)
q=o[r]
if(q===a)p=0
else p=q<a?-1:1
if(p>=0)q=b&&p===0
else q=!0
if(q)s=r+1
else t=r}return s},
mZ(a){return this.pa(a,!1)},
BK(a){var t,s=a.a,r=!1
if(!s.QK(this.b)){t=this.c
if(t==null||a.c.QK(t)){r=this.a
s=(r.d!==B.YI||B.Nm.tg(r.y,A.Gh(s)))&&!A.If(r,s,a.c)}else s=r}else s=r
return s},
V2(a){var t,s=this.e.q(0,a.b)
if(s==null)s=0
t=this.a
if(t.c===B.ik){t=t.e
t=s>=(t<1?1:t)}else{t=t.e
t=s<=(t<1?1:t)}return t},
UG(a,b){var t,s,r,q,p,o,n,m,l,k,j,i,h,g=this
for(t=J.I(u.C.a(a)),s=g.a,r=s.c===B.ik,q=b.a,p=b.b,o=s.z==null,n=g.b,m=n.a,n=n.b,l=0,k=0;t.G();){j=t.gl()
i=j.c
h=i.a
if(h>=q)i=h===q&&i.b<p
else i=!0
if(i){if(!g.BK(j))continue
l=g.V2(j)?l+1:0}else{i=!0
if(r)if(o)if(g.V2(j)){i=j.a
h=i.a
if(h>=m)h=h===m&&i.b<n
else h=!0
i=h||!A.lm(s,b)||A.If(s,i,b)}if(i)continue;++l}if(l>k)k=l}return new A.N4(l,k)}}
A.uO.prototype={
$2(a,b){return new A.N3(A.QA(A.B(a)),A.IZ(b),u.aS)},
$S:22}
A.Of.prototype={
$1(a){var t
u.O.a(a)
t=a.a
t.toString
return new A.N3(t,a,u.aZ)},
$S:23}
A.e.prototype={
$2(a,b){var t,s,r,q,p,o,n
A.B(a)
A.B(b)
try{t=A.rN(a,u.P.a(B.Ct.p(b,null)))
o=B.Ct.O(A.EF(["value",t],u.N,u.X),null)
return o}catch(n){s=A.Ru(n)
r=null
q=s
A:{if(q instanceof A.aE){r=s.a
break A}if(q instanceof A.AT){r=J.Rh(s.d)
break A}if(q instanceof A.lj){r=s.a
break A}r=J.Rh(s)
break A}p=r
r=u.N
return B.Ct.O(A.EF(["error",p],r,r),null)}},
$S:24};(function aliases(){var t=J.zh.prototype
t.u=t["["]
t=A.ar.prototype
t.M2=t.YW})();(function installTearOffs(){var t=hunkHelpers._static_2,s=hunkHelpers._static_1
t(J,"NE","yZ",25)
s(A,"Cy","tp",1)
s(A,"HB","Ab",26)
s(A,"z9","zC",27)
s(A,"Kv","eB",28)
s(A,"cG","Hz",29)
s(A,"U0","r0",30)})();(function inheritance(){var t=hunkHelpers.mixin,s=hunkHelpers.inherit,r=hunkHelpers.inheritMany
s(A.Mh,null)
r(A.Mh,[A.FK,J.vB,A.rY,J.m1,A.cX,A.Cf,A.Tp,A.Ge,A.zl,A.a7,A.MH,A.SO,A.U1,A.Fu,A.SU,A.S5,A.vI,A.Vj,A.Zr,A.te,A.il,A.vh,A.N6,A.HQ,A.VR,A.EK,A.Pb,A.Jc,A.ET,A.lY,A.GV,A.bn,A.GE,A.ar,A.Uk,A.zF,A.Sh,A.Rw,A.iP,A.ck,A.k5,A.VS,A.CD,A.aE,A.N3,A.c8,A.f,A.uC,A.tU,A.pq,A.th,A.ae,A.L2,A.Md,A.Tv,A.TK,A.N4,A.xU,A.at,A.WK,A.ZT])
r(J.vB,[J.yE,J.PE,J.J5,J.yP,J.Dw,J.qI,J.Dr])
r(J.J5,[J.zh,J.jd,A.eH])
r(J.zh,[J.iC,J.kd,J.c5])
s(J.BC,A.rY)
s(J.Po,J.jd)
r(J.qI,[J.im,J.kD])
r(A.cX,[A.BR,A.bQ,A.i1,A.oi,A.AM,A.q4])
r(A.BR,[A.Zy,A.QC])
s(A.ol,A.Zy)
s(A.Uq,A.QC)
r(A.Tp,[A.B0,A.Ay,A.E1,A.lc,A.dC,A.VX,A.mb,A.MF,A.ZE,A.y1,A.Cg,A.fD,A.EN,A.m8,A.qR,A.KV,A.Ip,A.cR,A.tv,A.m9,A.tK,A.VO,A.ci,A.Of])
s(A.jV,A.Uq)
r(A.Ge,[A.SH,A.Ez,A.az,A.vV,A.Eq,A.kS,A.Ud,A.C6,A.AT,A.ub,A.D,A.lj,A.UV])
r(A.bQ,[A.aL,A.MB,A.Gp,A.C5])
r(A.aL,[A.nH,A.A8,A.iK,A.i8])
s(A.xy,A.i1)
s(A.Zf,A.AM)
r(A.S5,[A.P0,A.w4])
s(A.mG,A.P0)
s(A.hJ,A.w4)
r(A.Vj,[A.hh,A.Xv])
s(A.XX,A.hh)
s(A.W0,A.Ez)
r(A.lc,[A.zx,A.jy])
r(A.il,[A.N5,A.uw])
r(A.E1,[A.ew,A.wN,A.UB,A.ra,A.E5,A.ti,A.OT,A.u5,A.GR,A.HV,A.uO,A.e])
s(A.b0,A.eH)
s(A.WB,A.b0)
s(A.ZG,A.WB)
s(A.DV,A.ZG)
s(A.V6,A.DV)
s(A.i,A.kS)
s(A.D0,A.Xv)
s(A.K8,A.Ud)
s(A.by,A.Uk)
r(A.zF,[A.oj,A.Mx,A.E3])
s(A.Gs,A.Sh)
s(A.D4,A.Ay)
r(A.AT,[A.bJ,A.eY])
r(A.ck,[A.h4,A.w9,A.ov,A.Rl,A.Td])
t(A.QC,A.ar)
t(A.WB,A.ar)
t(A.ZG,A.SU)})()
var v={G:typeof self!="undefined"?self:globalThis,typeUniverse:{eC:new Map(),tR:{},eT:{},tPV:{},sEA:[]},mangledGlobalNames:{KN:"int",CP:"double",lf:"num",qU:"String",a2:"bool",c8:"Null",zM:"List",Mh:"Object",T8:"Map",vm:"JSObject"},mangledNames:{},types:["a2(@)","@(@)","~(Mh?,Mh?)","KN(qU?)","@(@,qU)","@(qU)","~(qU,@)","0&()","KN(@)","KN(L2,L2)","qU(zM<Mh?>)","a2(T8<qU,@>)","@(T8<qU,@>)","a2(th)","a2(KN)","a2(L2)","a2(ae)","KN(ZT,ZT)","~(w9,iP)","a2(ZT)","N3<w9,zM<+first,key,last(iP,qU,iP)>>(w9,zM<+first,key,last(iP,qU,iP)>)","a2(+first,key,last(iP,qU,iP))","N3<KN,KN>(qU,@)","N3<KN,ae>(ae)","qU(qU,qU)","KN(@,@)","qU(Mh?)","T8<qU,@>(Mh?)","T8<qU,@>(T8<qU,@>)","ae(T8<qU,@>)","L2(T8<qU,@>)"],interceptorsByTag:null,leafTags:null,arrayRti:Symbol("$ti"),rttc:{"2;":(a,b)=>c=>c instanceof A.mG&&a.b(c.a)&&b.b(c.b),"3;first,key,last":(a,b,c)=>d=>d instanceof A.hJ&&a.b(d.a)&&b.b(d.b)&&c.b(d.c)}}
A.xb(v.typeUniverse,JSON.parse('{"iC":"zh","kd":"zh","c5":"zh","yE":{"a2":[],"y5":[]},"PE":{"y5":[]},"J5":{"vm":[]},"zh":{"vm":[]},"jd":{"zM":["1"],"bQ":["1"],"vm":[],"cX":["1"]},"BC":{"rY":[]},"Po":{"jd":["1"],"zM":["1"],"bQ":["1"],"vm":[],"cX":["1"]},"m1":{"An":["1"]},"qI":{"lf":[],"fR":["lf"]},"im":{"KN":[],"lf":[],"fR":["lf"],"y5":[]},"kD":{"lf":[],"fR":["lf"],"y5":[]},"Dr":{"qU":[],"fR":["qU"],"vX":[],"y5":[]},"BR":{"cX":["2"]},"Cf":{"An":["2"]},"Zy":{"BR":["1","2"],"cX":["2"],"cX.E":"2"},"ol":{"Zy":["1","2"],"BR":["1","2"],"bQ":["2"],"cX":["2"],"cX.E":"2"},"Uq":{"ar":["2"],"zM":["2"],"BR":["1","2"],"bQ":["2"],"cX":["2"]},"jV":{"Uq":["1","2"],"ar":["2"],"zM":["2"],"BR":["1","2"],"bQ":["2"],"cX":["2"],"ar.E":"2","cX.E":"2"},"SH":{"Ge":[]},"bQ":{"cX":["1"]},"aL":{"bQ":["1"],"cX":["1"]},"nH":{"aL":["1"],"bQ":["1"],"cX":["1"],"cX.E":"1","aL.E":"1"},"a7":{"An":["1"]},"i1":{"cX":["2"],"cX.E":"2"},"xy":{"i1":["1","2"],"bQ":["2"],"cX":["2"],"cX.E":"2"},"MH":{"An":["2"]},"A8":{"aL":["2"],"bQ":["2"],"cX":["2"],"cX.E":"2","aL.E":"2"},"oi":{"cX":["1"],"cX.E":"1"},"SO":{"An":["1"]},"AM":{"cX":["1"],"cX.E":"1"},"Zf":{"AM":["1"],"bQ":["1"],"cX":["1"],"cX.E":"1"},"U1":{"An":["1"]},"MB":{"bQ":["1"],"cX":["1"],"cX.E":"1"},"Fu":{"An":["1"]},"iK":{"aL":["1"],"bQ":["1"],"cX":["1"],"cX.E":"1","aL.E":"1"},"mG":{"P0":[],"S5":[]},"hJ":{"w4":[],"S5":[]},"vI":{"An":["1"]},"hh":{"Vj":["1"],"bQ":["1"],"cX":["1"]},"XX":{"hh":["1"],"Vj":["1"],"bQ":["1"],"cX":["1"]},"W0":{"Ge":[]},"az":{"Ge":[]},"vV":{"Ge":[]},"Tp":{"EH":[]},"Ay":{"EH":[]},"E1":{"EH":[]},"lc":{"EH":[]},"zx":{"EH":[]},"jy":{"EH":[]},"Eq":{"Ge":[]},"N5":{"il":["1","2"],"Fo":["1","2"],"T8":["1","2"],"il.K":"1","il.V":"2"},"Gp":{"bQ":["1"],"cX":["1"],"cX.E":"1"},"N6":{"An":["1"]},"C5":{"bQ":["N3<1,2>"],"cX":["N3<1,2>"],"cX.E":"N3<1,2>"},"HQ":{"An":["N3<1,2>"]},"P0":{"S5":[]},"w4":{"S5":[]},"VR":{"wL":[],"vX":[]},"EK":{"ib":[]},"Pb":{"An":["ib"]},"eH":{"vm":[]},"b0":{"Xj":["1"],"vm":[]},"DV":{"ar":["KN"],"b0":["KN"],"zM":["KN"],"Xj":["KN"],"bQ":["KN"],"vm":[],"cX":["KN"],"SU":["KN"]},"V6":{"n6":[],"ar":["KN"],"b0":["KN"],"zM":["KN"],"Xj":["KN"],"bQ":["KN"],"vm":[],"cX":["KN"],"SU":["KN"],"y5":[],"ar.E":"KN","SU.E":"KN"},"kS":{"Ge":[]},"i":{"Ge":[]},"GV":{"An":["1"]},"q4":{"cX":["1"],"cX.E":"1"},"D0":{"Vj":["1"],"bQ":["1"],"cX":["1"]},"GE":{"An":["1"]},"il":{"T8":["1","2"]},"Vj":{"bQ":["1"],"cX":["1"]},"Xv":{"Vj":["1"],"bQ":["1"],"cX":["1"]},"uw":{"il":["qU","@"],"T8":["qU","@"],"il.K":"qU","il.V":"@"},"i8":{"aL":["qU"],"bQ":["qU"],"cX":["qU"],"cX.E":"qU","aL.E":"qU"},"Ud":{"Ge":[]},"K8":{"Ge":[]},"by":{"Uk":["Mh?","qU"]},"iP":{"fR":["iP"]},"KN":{"lf":[],"fR":["lf"]},"zM":{"bQ":["1"],"cX":["1"]},"lf":{"fR":["lf"]},"qU":{"fR":["qU"],"vX":[]},"ck":{"q8":[]},"C6":{"Ge":[]},"Ez":{"Ge":[]},"AT":{"Ge":[]},"bJ":{"Ge":[]},"eY":{"Ge":[]},"ub":{"Ge":[]},"D":{"Ge":[]},"lj":{"Ge":[]},"UV":{"Ge":[]},"k5":{"Ge":[]},"VS":{"Ge":[]},"f":{"Ko":[]},"h4":{"q8":[]},"w9":{"q8":[]},"ov":{"q8":[]},"Rl":{"q8":[]},"Td":{"q8":[]},"n6":{"zM":["KN"],"bQ":["KN"],"cX":["KN"]}}'))
A.FF(v.typeUniverse,JSON.parse('{"QC":2,"b0":1,"Xv":1,"zF":2}'))
var u=(function rtii(){var t=A.q7
return{e:t("Td"),U:t("fR<@>"),M:t("XX<qU>"),k:t("iP"),Q:t("bQ<@>"),c:t("Ge"),Z:t("EH"),O:t("ae"),F:t("L2"),Y:t("th"),x:t("h4"),R:t("cX<@>"),r:t("cX<KN>"),n:t("jd<ae>"),W:t("jd<L2>"),_:t("jd<th>"),B:t("jd<xU>"),D:t("jd<zM<Mh?>>"),J:t("jd<T8<qU,Mh>>"),v:t("jd<T8<qU,@>>"),d:t("jd<T8<qU,Mh?>>"),l:t("jd<T8<qU,qU?>>"),f:t("jd<Mh>"),w:t("jd<Md>"),s:t("jd<qU>"),bh:t("jd<ZT>"),b:t("jd<@>"),t:t("jd<KN>"),T:t("PE"),m:t("vm"),L:t("c5"),p:t("Xj<@>"),d0:t("zM<L2>"),C:t("zM<+first,key,last(iP,qU,iP)>"),j:t("zM<@>"),bn:t("zM<Mh?>"),aZ:t("N3<KN,ae>"),aS:t("N3<KN,KN>"),cp:t("N3<w9,zM<+first,key,last(iP,qU,iP)>>"),P:t("T8<qU,@>"),bI:t("T8<qU,KN>"),G:t("T8<@,@>"),b3:t("A8<zM<Mh?>,qU>"),a:t("c8"),K:t("Mh"),i:t("w9"),cY:t("VY"),cD:t("+()"),A:t("+(KN,qU)"),bQ:t("+first,key,last(iP,qU,iP)"),a0:t("ib"),N:t("qU"),q:t("qU(zM<Mh?>)"),E:t("ov"),bW:t("y5"),o:t("kd"),cJ:t("Rl"),h:t("ZT"),aJ:t("q4<+first,key,last(iP,qU,iP)>"),y:t("a2"),V:t("CP"),z:t("@"),S:t("KN"),bc:t("b8<c8>?"),aQ:t("vm?"),a4:t("zM<th>?"),aL:t("zM<@>?"),cO:t("T8<qU,@>?"),X:t("Mh?"),u:t("qU?"),g:t("bn?"),cG:t("a2?"),dd:t("CP?"),I:t("KN?"),ae:t("lf?"),H:t("lf"),cQ:t("~(qU,@)")}})();(function constants(){var t=hunkHelpers.makeConstList
B.Ok=J.vB.prototype
B.Nm=J.jd.prototype
B.jn=J.im.prototype
B.CD=J.qI.prototype
B.xB=J.Dr.prototype
B.DG=J.c5.prototype
B.Ub=J.J5.prototype
B.ZQ=J.iC.prototype
B.vB=J.kd.prototype
B.Gw=new A.Fu(A.q7("Fu<0&>"))
B.O4=function getTagFallback(o) {
  var s = Object.prototype.toString.call(o);
  return s.substring(8, s.length - 1);
}
B.Yq=function() {
  var toStringFunction = Object.prototype.toString;
  function getTag(o) {
    var s = toStringFunction.call(o);
    return s.substring(8, s.length - 1);
  }
  function getUnknownTag(object, tag) {
    if (/^HTML[A-Z].*Element$/.test(tag)) {
      var name = toStringFunction.call(object);
      if (name == "[object Object]") return null;
      return "HTMLElement";
    }
  }
  function getUnknownTagGenericBrowser(object, tag) {
    if (object instanceof HTMLElement) return "HTMLElement";
    return getUnknownTag(object, tag);
  }
  function prototypeForTag(tag) {
    if (typeof window == "undefined") return null;
    if (typeof window[tag] == "undefined") return null;
    var constructor = window[tag];
    if (typeof constructor != "function") return null;
    return constructor.prototype;
  }
  function discriminator(tag) { return null; }
  var isBrowser = typeof HTMLElement == "function";
  return {
    getTag: getTag,
    getUnknownTag: isBrowser ? getUnknownTagGenericBrowser : getUnknownTag,
    prototypeForTag: prototypeForTag,
    discriminator: discriminator };
}
B.wb=function(getTagFallback) {
  return function(hooks) {
    if (typeof navigator != "object") return hooks;
    var userAgent = navigator.userAgent;
    if (typeof userAgent != "string") return hooks;
    if (userAgent.indexOf("DumpRenderTree") >= 0) return hooks;
    if (userAgent.indexOf("Chrome") >= 0) {
      function confirm(p) {
        return typeof window == "object" && window[p] && window[p].name == p;
      }
      if (confirm("Window") && confirm("HTMLElement")) return hooks;
    }
    hooks.getTag = getTagFallback;
  };
}
B.KU=function(hooks) {
  if (typeof dartExperimentalFixupGetTag != "function") return hooks;
  hooks.getTag = dartExperimentalFixupGetTag(hooks.getTag);
}
B.dk=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Firefox") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "GeoGeolocation": "Geolocation",
    "Location": "!Location",
    "WorkerMessageEvent": "MessageEvent",
    "XMLDocument": "!Document"};
  function getTagFirefox(o) {
    var tag = getTag(o);
    return quickMap[tag] || tag;
  }
  hooks.getTag = getTagFirefox;
}
B.xi=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Trident/") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "HTMLDDElement": "HTMLElement",
    "HTMLDTElement": "HTMLElement",
    "HTMLPhraseElement": "HTMLElement",
    "Position": "Geoposition"
  };
  function getTagIE(o) {
    var tag = getTag(o);
    var newTag = quickMap[tag];
    if (newTag) return newTag;
    if (tag == "Object") {
      if (window.DataView && (o instanceof window.DataView)) return "DataView";
    }
    return tag;
  }
  function prototypeForTagIE(tag) {
    var constructor = window[tag];
    if (constructor == null) return null;
    return constructor.prototype;
  }
  hooks.getTag = getTagIE;
  hooks.prototypeForTag = prototypeForTagIE;
}
B.fQ=function(hooks) {
  var getTag = hooks.getTag;
  var prototypeForTag = hooks.prototypeForTag;
  function getTagFixed(o) {
    var tag = getTag(o);
    if (tag == "Document") {
      if (!!o.xmlVersion) return "!Document";
      return "!HTMLDocument";
    }
    return tag;
  }
  function prototypeForTagFixed(tag) {
    if (tag == "Document") return null;
    return prototypeForTag(tag);
  }
  hooks.getTag = getTagFixed;
  hooks.prototypeForTag = prototypeForTagFixed;
}
B.i7=function(hooks) { return hooks; }

B.Ct=new A.by()
B.Eq=new A.k5()
B.zt=new A.zl()
B.Qk=new A.E3()
B.Hd=new A.aE("\u8bb0\u5f55 ID \u91cd\u590d",null)
B.bS=new A.aE("\u5907\u4efd\u6587\u4ef6\u4e0d\u80fd\u8d85\u8fc7 10 MB",null)
B.r5=new A.aE("\u8bb0\u5f55\u5173\u8054\u7684\u4e60\u60ef\u4e0d\u5b58\u5728",null)
B.f7=new A.aE("\u5f52\u6863\u65e5\u671f\u8303\u56f4\u65e0\u6548",null)
B.Of=new A.aE("\u5012\u6570\u65e5\u6216\u4e13\u6ce8\u8bb0\u5f55\u6570\u91cf\u5df2\u8fbe\u4e0a\u9650",null)
B.xW=new A.aE("\u8bb0\u5f55\u65e5\u671f\u4e0e\u4fdd\u5b58\u7684\u5468\u671f\u4e0d\u4e00\u81f4",null)
B.BM=new A.aE("\u63d0\u9192\u5173\u8054\u7684\u4e60\u60ef\u4e0d\u5b58\u5728",null)
B.U6=new A.aE("\u5907\u4efd\u65e5\u671f\u65e0\u6548",null)
B.TT=new A.aE("\u4e13\u6ce8\u8bb0\u5f55\u65e0\u6548",null)
B.MI=new A.aE("\u6807\u8bc6\u8272\u65e0\u6548",null)
B.ZD=new A.aE("\u5907\u4efd\u5468\u671f\u65e0\u6548",null)
B.Sk=new A.aE("\u4e0d\u652f\u6301\u7684\u8ba1\u65f6\u64cd\u4f5c",null)
B.VG=new A.aE("\u672a\u77e5\u8ba1\u65f6\u6a21\u5f0f",null)
B.Dj=new A.aE("\u5907\u4efd\u6587\u672c\u65e0\u6548\u6216\u8fc7\u957f",null)
B.Ig=new A.aE("\u63d0\u9192\u5f00\u5173\u65e0\u6548",null)
B.dg=new A.aE("\u661f\u671f\u8ba1\u5212\u65e0\u6548",null)
B.tE=new A.aE("\u5907\u4efd\u5bf9\u8c61\u7ed3\u6784\u65e0\u6548",null)
B.fk=new A.aE("\u4e60\u60ef\u65f6\u95f4\u8303\u56f4\u65e0\u6548",null)
B.zJ=new A.aE("\u5907\u4efd\u6570\u503c\u65e0\u6548",null)
B.PL=new A.aE("\u5012\u6570\u65e5\u91cd\u590d\u6216\u7f6e\u9876\u8fc7\u591a",null)
B.x2=new A.aE("\u5907\u4efd\u679a\u4e3e\u5b57\u6bb5\u65e0\u6548",null)
B.S0=new A.aE("\u91cd\u590d\u7684\u4e13\u6ce8\u8ba1\u65f6",null)
B.PE=new A.aE("\u5907\u4efd\u5217\u8868\u65e0\u6548\u6216\u6761\u76ee\u8fc7\u591a",null)
B.r7=new A.aE("\u63d0\u9192 ID \u6216\u65f6\u95f4\u91cd\u590d",null)
B.Mb=new A.aE("\u4e60\u60ef ID \u91cd\u590d",null)
B.Yd=new A.aE("\u8bf7\u9009\u62e9\u884c\u6b62\u5bfc\u51fa\u7684 version 1 JSON \u5907\u4efd",null)
B.DY=new A.aE("\u5012\u6570\u65e5\u8bbe\u7f6e\u65e0\u6548",null)
B.ik=new A.h4(0,"goal")
B.P0=new A.h4(1,"quota")
B.A3=new A.Mx(null)
B.nX=new A.oj(null)
B.eo=t([B.ik,B.P0],A.q7("jd<h4>"))
B.YI=new A.w9(0,"daily")
B.Hy=new A.w9(1,"weekly")
B.aS=new A.w9(2,"monthly")
B.Nc=new A.w9(3,"once")
B.Os=t([B.YI,B.Hy,B.aS,B.Nc],A.q7("jd<w9>"))
B.OD=new A.ov(0,"auto")
B.jX=new A.ov(1,"fixed")
B.fJ=t([B.OD,B.jX],A.q7("jd<ov>"))
B.iN=new A.Rl(0,"system")
B.j7=new A.Rl(1,"light")
B.ws=new A.Rl(2,"dark")
B.xN=t([B.iN,B.j7,B.ws],A.q7("jd<Rl>"))
B.dn=t([],u.W)
B.hU=t([],u.b)
B.xD=t([],A.q7("jd<+first,key,last(iP,qU,iP)>"))
B.iq=t(["blue","gold","coral","cyan","sage","sky","wheat","mist","teal","sun","orange","ice"],u.s)
B.IO=new A.Td(0,"home")
B.Du=new A.Td(1,"selfDiscipline")
B.ir=new A.Td(2,"stats")
B.l7=new A.Td(3,"profile")
B.Y3=new A.Td(4,"focus")
B.Yu=t([B.IO,B.Du,B.ir,B.l7,B.Y3],A.q7("jd<Td>"))
B.dt=t([1,2,3,4,5,6,7],u.t)
B.dO=new A.pq("reading","\u9605\u8bfb 10 \u5206\u949f","\u8bfb\u6ee1 10 \u5206\u949f\u8bb0 1 \u6b21\u3002",B.ik,B.YI,1,B.dt)
B.OK=new A.pq("walking","\u6563\u6b65 15 \u5206\u949f","\u6563\u6b65 15 \u5206\u949f\u540e\u8bb0 1 \u6b21\u3002",B.ik,B.YI,1,B.dt)
B.Sb=t([1,2,3,4,5],u.t)
B.BV=new A.pq("stretch","\u5de5\u4f5c\u65e5\u62c9\u4f38","\u5468\u4e00\u81f3\u5468\u4e94\uff0c\u62c9\u4f38\u4e00\u6b21\u8bb0 1 \u6b21\u3002",B.ik,B.YI,1,B.Sb)
B.Hu=new A.pq("exercise","\u8fd0\u52a8","\u4e00\u5468\u5b89\u6392 3 \u6b21\uff0c\u65f6\u95f4\u7531\u4f60\u51b3\u5b9a\u3002",B.ik,B.Hy,3,B.dt)
B.Tz=new A.pq("monthly-review","\u6bcf\u6708\u590d\u76d8","\u6574\u7406\u672c\u6708\u6536\u83b7\uff0c\u5199\u4e0b\u4e0b\u6708\u8ba1\u5212\u3002",B.ik,B.aS,1,B.dt)
B.PT=new A.pq("takeout","\u5c11\u70b9\u5916\u5356","\u6bcf\u70b9\u4e00\u6b21\u5916\u5356\u8bb0 1 \u6b21\u3002",B.P0,B.Hy,2,B.dt)
B.Y7=new A.pq("milk-tea","\u5c11\u559d\u5976\u8336","\u6bcf\u559d\u4e00\u676f\u8bb0 1 \u6b21\u3002",B.P0,B.Hy,2,B.dt)
B.aw=new A.pq("short-video","\u5c11\u5237\u77ed\u89c6\u9891","\u6bcf\u6253\u5f00\u4e00\u6b21\u77ed\u89c6\u9891\u8bb0 1 \u6b21\u3002",B.P0,B.YI,2,B.dt)
B.aa=t([B.dO,B.OK,B.BV,B.Hu,B.Tz,B.PT,B.Y7,B.aw],A.q7("jd<pq>"))
B.vJ={settle:0,pause:1,resume:2,extend:3,cancel:4}
B.HL=new A.XX(B.vJ,5,u.M)
B.Xe={quick:0,pomodoro:1,custom:2,break:3}
B.jk=new A.XX(B.Xe,4,u.M)
B.h0=A.xq("Mh")
B.iY=A.xq("n6")})();(function staticFields(){$.z=null
$.xg=A.QI([],u.f)
$.xu=null
$.i0=null
$.Hb=null
$.a=null
$.u=null
$.x7=null
$.x=null
$.vv=null
$.K=null
$.lb=A.QI([],A.q7("jd<zM<Mh>?>"))
$.MT=A.QI([],u.n)
$.wH=A.QI([],u.W)
$.cI=null
$.rr=A.Fl(u.S,u.O)})();(function lazyInitializers(){var t=hunkHelpers.lazyFinal
t($,"fa","wQ",()=>A.m("_$dart_dartClosure"))
t($,"cK","C",()=>A.m("_$dart_dartClosure_dartJSInterop"))
t($,"pX","Ve",()=>A.QI([new J.BC()],A.q7("jd<rY>")))
t($,"U2","Sn",()=>A.cM(A.S7({
toString:function(){return"$receiver$"}})))
t($,"NJ","lq",()=>A.cM(A.S7({$method$:null,
toString:function(){return"$receiver$"}})))
t($,"Re","N9",()=>A.cM(A.S7(null)))
t($,"fN","iI",()=>A.cM(function(){var $argumentsExpr$="$arguments$"
try{null.$method$($argumentsExpr$)}catch(s){return s.message}}()))
t($,"qi","UN",()=>A.cM(A.S7(void 0)))
t($,"rZ","Zh",()=>A.cM(function(){var $argumentsExpr$="$arguments$"
try{(void 0).$method$($argumentsExpr$)}catch(s){return s.message}}()))
t($,"BX","cP",()=>A.cM(A.Mj(null)))
t($,"tt","c3",()=>A.cM(function(){try{null.$method$}catch(s){return s.message}}()))
t($,"dt","HK",()=>A.cM(A.Mj(void 0)))
t($,"A7","r1",()=>A.cM(function(){try{(void 0).$method$}catch(s){return s.message}}()))
t($,"ez","pN",()=>A.nu("^([+-]?\\d{4,6})-?(\\d\\d)-?(\\d\\d)(?:[ T](\\d\\d)(?::?(\\d\\d)(?::?(\\d\\d)(?:[.,](\\d+))?)?)?( ?[zZ]| ?([-+])(\\d\\d)(?::?(\\d\\d))?)?)?$"))
t($,"X0","t8",()=>A.CU(B.h0))})();(function nativeSupport(){!function(){var t=function(a){var n={}
n[a]=1
return Object.keys(hunkHelpers.convertToFastObject(n))[0]}
v.getIsolateTag=function(a){return t("___dart_"+a+v.isolateTag)}
var s="___dart_isolate_tags_"
var r=Object[s]||(Object[s]=Object.create(null))
var q="_ZxYxX"
for(var p=0;;p++){var o=t(q+"_"+p+"_")
if(!(o in r)){r[o]=1
v.isolateTag=o
break}}v.dispatchPropertyName=v.getIsolateTag("dispatch_record")}()
hunkHelpers.setOrUpdateInterceptorsByTag({ArrayBufferView:A.eH,Uint8Array:A.V6})
hunkHelpers.setOrUpdateLeafTags({ArrayBufferView:false,Uint8Array:false})
A.b0.$nativeSuperclassTag="ArrayBufferView"
A.WB.$nativeSuperclassTag="ArrayBufferView"
A.ZG.$nativeSuperclassTag="ArrayBufferView"
A.DV.$nativeSuperclassTag="ArrayBufferView"})()
Function.prototype.$1=function(a){return this(a)}
Function.prototype.$2=function(a,b){return this(a,b)}
Function.prototype.$0=function(){return this()}
Function.prototype.$2$1=function(a){return this(a)}
Function.prototype.$1$0=function(){return this()}
Function.prototype.$3=function(a,b,c){return this(a,b,c)}
Function.prototype.$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$1$1=function(a){return this(a)}
convertAllToFastObject(w)
convertToFastObject($);(function(a){if(typeof document==="undefined"){a(null)
return}if(typeof document.currentScript!="undefined"){a(document.currentScript)
return}var t=document.scripts
function onLoad(b){for(var r=0;r<t.length;++r){t[r].removeEventListener("load",onLoad,false)}a(b.target)}for(var s=0;s<t.length;++s){t[s].addEventListener("load",onLoad,false)}})(function(a){v.currentScript=a
var t=A.E2
if(typeof dartMainRunner==="function"){dartMainRunner(t,[])}else{t([])}})})()