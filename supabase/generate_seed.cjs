// Generate the catalog seed from the existing Dart demo inventory.
const fs = require('fs');
const input = fs.readFileSync('lib/data/demo_inventory.dart', 'utf8');
const blocks = [...input.matchAll(/  CarModel\(([\s\S]*?)\n  \),/g)].map(m => m[1]);
if (blocks.length !== 30) throw Error('Expected exactly 30 cars');
const categories = ['Economy', 'SUV', 'Sports', 'Family', 'Luxury', 'Electric'];
const images = ['demo_sedan.png', 'demo_suv.png', 'demo_sports.png', 'demo_suv.png', 'demo_sports.png', 'demo_sedan.png'];
function value(block, name, fallback) {
  const match = block.match(new RegExp('\\b' + name + ":\\s*(?:'([^']*)'|([^,\\n]+))"));
  if (!match) return fallback;
  const v = match[1] ?? match[2].trim();
  if (v === 'null') return null;
  if (v === 'true' || v === 'false') return v === 'true';
  return /^\d+(\.\d+)?$/.test(v) ? Number(v) : v;
}
function sql(v) { return v === null ? 'null' : typeof v === 'string' ? "'" + v.replaceAll("'", "''") + "'" : String(v); }
const catRows = categories.map((c, i) => `(${[c,c,'assets/images/'+images[i],i].map(sql).join(',')})`);
const columns = ['seed_key','category_id','brand','model','model_year','show_year','image_asset_path','daily_price_minor','currency','rating','trip_count','location','distance_miles','transmission','fuel_type','seat_count','instant_book_eligible'];
const rows = blocks.map(b => {
  const category = value(b, 'category');
  const values = [value(b,'id'),null,value(b,'brand'),value(b,'model'),value(b,'year'),value(b,'showYear',true),value(b,'imageAssetPath'),Math.round(value(b,'dailyRentalPrice')*100),value(b,'currency','USD'),value(b,'rating',4.7),value(b,'tripCount',8),value(b,'location','New York'),value(b,'distanceMiles',1.9),value(b,'transmission','Automatic'),value(b,'fuelType','Petrol'),value(b,'seatCount',5),value(b,'instantBookEligible',false)].map(sql);
  values[1] = `(select id from public.car_categories where seed_key=${sql(category)})`;
  return `(${values.join(',')})`;
});
fs.writeFileSync('supabase/seed.sql', '-- Generated from the existing demo inventory; all values are samples.\n' +
  'insert into public.car_categories(seed_key,name,image_asset_path,sort_order) values\n' + catRows.join(',\n') + ' on conflict(seed_key) do nothing;\n' +
  `insert into public.cars(${columns.join(',')}) values\n` + rows.join(',\n') + ' on conflict(seed_key) do nothing;\n');
