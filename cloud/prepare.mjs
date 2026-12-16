// Prepare a clean deployment directory; requires only Node. No credentials in the tree.
import { readFileSync, copyFileSync, cpSync, mkdirSync, writeFileSync } from 'node:fs'
import { resolve, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const src=dirname(fileURLToPath(import.meta.url)), target=process.argv[2]
const id=process.env.RIFT_D1_ID||''
if(!target||!/^[a-f\d]{8}-(?:[a-f\d]{4}-){3}[a-f\d]{12}$/i.test(id)||/^0{8}-0{4}-/.test(id))throw Error('Provide a fresh output directory and the game D1 binding via RIFT_D1_ID')
const dir=resolve(target),settings=JSON.parse(readFileSync(join(src,'wrangler.example.json'),'utf8'))
settings.d1_databases[0].database_id=id
mkdirSync(dir)
for(const f of ['worker.mjs','rules.mjs'])copyFileSync(join(src,f),join(dir,f))
cpSync(join(src,'site'),join(dir,'public'),{recursive:true})
for(const name of ['banner_dungeon','banner_tower','banner_world_boss','icon_boss','icon_dungeon','icon_tower']){
  copyFileSync(join(src,'../assets/art/r58',name+'.webp'),join(dir,'public',name+'.webp'))
}
for(const path of ['assets/sprites/r35_character_atlas.png','assets/art/r36/tile_grass.png','assets/art/r36/tile_stone.png','assets/art/r36/tile_basalt.png']){
  copyFileSync(join(src,'..',path),join(dir,'public',path.split('/').at(-1)))
}
writeFileSync(join(dir,'wrangler.json'),JSON.stringify(settings,null,2)+'\n')
