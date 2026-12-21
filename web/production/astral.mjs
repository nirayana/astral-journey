// Netlify's JS handler only handles HTTP, city lookup and civil clock conversion.
// All chart operations execute the same Swift binary as the loopback preview.
import { execFile } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";

export const config = {
  path: "/api/*",
  rateLimit: { windowLimit: 90, windowSize: 60, aggregateBy: ["ip", "domain"] }
};

const runtime = join(process.cwd(), "runtime");
const operations = new Set(["calculate", "birth-chart", "reading", "solar-return", "almanac",
  "transit-snapshot", "daily", "transits", "alerts", "sensitivity", "matching", "strength", "offset"]);
const respond = (data, status = 200) => Response.json(data, {status, headers: {
  "Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff"
}});
const error = (message, status = 400) => respond({error: message}, status);
const fold = value => value.trim().normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
const zones = new Set();
const cities = readFileSync(join(runtime, "places.tsv"), "utf8").trimEnd().split("\n").map(line => {
  const [name, alias, state, country, lat, lon, time_zone] = line.split("\t");
  zones.add(time_zone);
  return {keys:[fold(name), fold(alias)], place:{name, state, country, lat:+lat, lon:+lon, time_zone}};
});
function search(query) {
  const [q, region] = fold(query).split(",").map(fold);
  const matches = [];
  if (q.length < 2) return matches;
  for (const {keys, place} of cities) {
    if (!keys.some(key => key.startsWith(q))) continue;
    if (region && ![place.state, place.country].some(v => fold(v).startsWith(region))) continue;
    matches.push(place);
    if (matches.length === 8) break;
  }
  return matches;
}

// Round-trip both candidate UTC instants on either side of a clock change.
// Honour a supplied offset, which disambiguates a repeated hour.
function offsetAt(zone, ms) {
  if (!zones.has(zone)) throw Error("Select a city or provide a UTC offset.");
  const format = new Intl.DateTimeFormat("en-GB", {timeZone:zone, year:"numeric", month:"numeric",
    day:"numeric", hour:"numeric", minute:"numeric", second:"numeric", hourCycle:"h23"});
  const c = Object.fromEntries(format.formatToParts(ms).map(p=>[p.type, +p.value]));
  return (Date.UTC(c.year,c.month-1,c.day,c.hour,c.minute,c.second) - Math.floor(ms/1000)*1000)/3600000;
}
function localOffset(b) {
  const {year,month,day,hour,minute,second=0} = b;
  if (![year,month,day,hour,minute,second].every(Number.isInteger) || year<1850 || year>2147 ||
      month<1 || month>12 || day<1 || day>31 || hour<0 || hour>23 || minute<0 || minute>59 ||
      second<0 || second>59) throw Error("Check the birth date and local time.");
  const stamp = Date.UTC(year,month-1,day,hour,minute,second);
  if (new Date(stamp).getUTCDate()!==day) throw Error("Check the calendar date.");
  const offsets = new Set([-1,0,1].map(d => offsetAt(b.time_zone,stamp+d*86400000)));
  const valid = [...offsets].filter(o => offsetAt(b.time_zone,stamp-o*3600000)===o);
  if (!valid.length) throw Error("The clocks skipped this time. Check the local birth time.");
  if (valid.length>1) throw Error("The clocks repeated this hour. Enter the UTC offset at birth in settings.");
  return valid[0];
}
function resolve(b) {
  if (!b || typeof b!=="object" || Array.isArray(b)) throw Error("Expected a birth record.");
  if (b.tz_offset === undefined) b.tz_offset = localOffset(b);
  if (!Number.isFinite(b.tz_offset) || Math.abs(b.tz_offset)>14) throw Error("Check the UTC offset.");
}
function calculate(operation, data) {
  return new Promise((done, fail) => {
    const child = execFile(join(runtime,"BirthChart"), [operation], {
      cwd:runtime, env:{TZ:"UTC", LANG:"C.UTF-8"}, timeout:24000, killSignal:"SIGKILL", maxBuffer:5*1024*1024
    }, (err, output) => {
      if (err) return fail(err);
      try {
        const result = JSON.parse(output);
        for (const chart of [result,result.boy_chart,result.girl_chart]) {
          const sav = chart?.ashtakavarga?.sarvashtakavarga;
          if (sav && "is337_valid" in sav) {
            sav.is_337_valid = sav.is337_valid;
            delete sav.is337_valid;
          }
        }
        done(result);
      } catch (e) { fail(e); }
    });
    child.stdin.on("error",()=>{});
    child.stdin.end(JSON.stringify(data));
  });
}
export default async function handler(request) {
  const url = new URL(request.url);
  const op = url.pathname.slice(5);
  if (request.method==="GET" && op==="health") {
    return respond({status:"ok", engine:"AstralEngine", ephemeris:"Nirayana", engine_version:3});
  }
  if (request.method==="GET" && op==="cities") return respond(search((url.searchParams.get("q")||"").slice(0,120)));
  if (op==="pdf") return error("Use the browser print dialog to save a PDF.",503);
  if (!operations.has(op)) return error("Unknown endpoint.",404);
  if (request.method!=="POST") return error("Use POST.",405);
  if (request.headers.get("content-type")?.split(";")[0]!=="application/json") return error("Expected JSON.",415);
  if (Number(request.headers.get("content-length"))>4096) return error("Expected a small birth record.",413);
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength>4096) return error("Expected a small birth record.",413);
  let data;
  try { data=JSON.parse(new TextDecoder().decode(bytes)); }
  catch { return error("Invalid JSON."); }
  try {
    if (op==="matching") { resolve(data?.boy); resolve(data?.girl); }
    else if (op==="daily" && zones.has(data?.time_zone)) {
      if (data.start) {
        const [year,month,day] = data.start.split("-").map(Number);
        data.tz_offset=localOffset({year,month,day,hour:12,minute:0,time_zone:data.time_zone});
      } else data.tz_offset=offsetAt(data.time_zone,Date.now());
    } else resolve(data);
    if (op==="offset") return respond({tz_offset:data.tz_offset});
    if (op==="transit-snapshot" && data.transit_tz_offset===undefined && zones.has(data.transit_time_zone)) {
      data.transit_tz_offset=offsetAt(data.transit_time_zone,(data.as_of ?? Math.floor(Date.now()/1000))*1000);
    }
  } catch (e) { return error(e instanceof TypeError ? "Check the input fields." : e.message); }
  try {
    let result=await calculate(op,data);
    if (op==="solar-return" && data.return_tz_offset===undefined && zones.has(data.return_time_zone)) {
      const offset=offsetAt(data.return_time_zone,result.instant*1000);
      if (offset!==data.tz_offset) result=await calculate(op,{...data,return_tz_offset:offset});
    }
    return respond(result);
  } catch (e) {
    if (e.code===2) return error("Check the date (1850–2049), time, coordinates and calculation settings.");
    // Log only the class of failure. Never serialize an error with stdin or output.
    console.error("Chart engine failure", op, e.code || e.signal || "output",process.arch);
    return error("The chart engine is temporarily unavailable.",503);
  }
}
