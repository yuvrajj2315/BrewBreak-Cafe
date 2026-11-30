import json,uuid,pathlib
root=pathlib.Path('/mnt/data/brewbreak_real_build')
rows=json.loads((root/'supabase/menu.json').read_text())
combos=[('Mini Break','Masala Chai + Classic Maggi',79),('Study Buddy','Classic Cold Coffee + Veg Grilled Sandwich',129),('Crunch Break','Aloo Tikki Burger + Classic Fries',129),('Wrap & Sip','Paneer Tikka Wrap + Lemon Iced Tea',179),('Chicken Break','Chicken Grilled Sandwich + Classic Cold Coffee',189),('Pasta Break','White Sauce Pasta + Fresh Lime Water',159)]
# specials includes Club Sandwich already present in source? add only if missing
if not any(r[1]=='BrewBreak Club Sandwich (Veg)' for r in rows): rows.append(['Sandwiches','BrewBreak Club Sandwich (Veg)',159,'veg'])
if not any(r[1]=='Campus Loaded Fries' for r in rows):rows.append(['Snacks & Quick Bites','Campus Loaded Fries',139,'veg'])
entries=[(r[1],r[0],r[2],r[3],'menu','') for r in rows]+[(x[0],'Student Combos',x[2],'nonveg' if x[0]=='Chicken Break' else 'veg','combo',x[1]) for x in combos]
def esc(s):return str(s).replace("'","''")
seed='\n'.join("insert into public.products (id,name,category,price,diet,type,description,sort_order) values ('%s','%s','%s',%d,'%s','%s','%s',%d) on conflict (id) do nothing;"%(uuid.uuid5(uuid.NAMESPACE_DNS,'brewbreak-'+x[4]+'-'+x[0]),esc(x[0]),esc(x[1]),x[2],x[3],x[4],esc(x[5]),i) for i,x in enumerate(entries))
(root/'supabase/seed.sql').write_text('-- Run after schema.sql. Seed uses stable UUIDs and does not overwrite admin-edited prices.\n'+seed+'\n')
print(len(rows),len(entries))
