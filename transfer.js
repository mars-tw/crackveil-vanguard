'use strict';

(async function offerBackups() {
  const names = new Set([
    'campaign.cfg', 'veil_echo.cfg', 'campaign_pets.cfg', 'coin_summon_pets.cfg',
    'crackveil_achievements.cfg', 'crackveil_audio.cfg', 'crackveil_settings.cfg',
    'crackveil_first_run.cfg', 'crackveil_guide.cfg'
  ]);
  const byId = id => document.getElementById(id);
  const groups = new Map();
  let blocked = false;
  const limit = 6 * 1024 * 1024;

  function encode(data) {
    let s = '';
    for (let i = 0; i < data.length; i += 16384) {
      s += String.fromCharCode(...data.subarray(i, i + 16384));
    }
    return btoa(s);
  }

  function readDatabase() {
    return new Promise((resolve, reject) => {
      const req = indexedDB.open('/userfs');
      let absent = false;
      // Opening without a version uses the existing one. Never create or migrate a database.
      req.onupgradeneeded = () => { absent = true; req.transaction.abort(); };
      req.onerror = () => absent ? resolve() : reject(req.error);
      req.onblocked = () => reject(new Error('blocked'));
      req.onsuccess = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains('FILE_DATA')) {
          db.close();
          resolve();
          return;
        }
        const tx = db.transaction('FILE_DATA', 'readonly');
        tx.oncomplete = () => { db.close(); resolve(); };
        tx.onabort = () => { db.close(); reject(tx.error); };
        const store = tx.objectStore('FILE_DATA');
        const cursor = store.openKeyCursor(IDBKeyRange.bound('/userfs/', '/userfs/\uffff'));
        cursor.onsuccess = () => {
          const row = cursor.result;
          if (!row) return;
          const key = row.primaryKey;
          const slash = key.lastIndexOf('/');
          const dir = key.slice(0, slash);
          const name = key.slice(slash + 1);
          if (names.has(name)) {
            const request = store.get(key);
            request.onsuccess = () => {
              const data = request.result?.contents;
              if (!data) return;
              const bytes = new Uint8Array(data);
              if (!bytes.length) return;
              if (bytes.length > limit) { blocked = true; return; }
              if (!groups.has(dir)) groups.set(dir, Object.create(null));
              groups.get(dir)[name] = encode(bytes);
            };
          }
          row.continue();
        };
      };
    });
  }

  try {
    if (typeof indexedDB.databases !== 'function' ||
        (await indexedDB.databases()).some(db => db.name === '/userfs')) {
      await readDatabase();
    }
  } catch { blocked = true; }

  // A generic campaign.cfg alone might belong to another title on the same host.
  const saves = [...groups.values()].filter(files => files['veil_echo.cfg'] ||
    (files['campaign.cfg'] && Object.keys(files).some(k => k.startsWith('crackveil_'))));
  try {
    const old = localStorage.getItem('crackveil_meta_v1');
    if (old && !saves.some(files => files['veil_echo.cfg'] === old)) {
      if (old.length <= limit * 4 / 3 && atob(old).length) saves.push({'veil_echo.cfg':old});
      else blocked = true;
    }
  } catch { blocked = true; }

  if (!saves.length && !blocked) return;
  byId('carry').hidden = false;
  const warning = blocked ? '有部分資料讀不到。請用原本玩遊戲的裝置開啟這一頁，先別清除網站資料。' : '';
  if (!saves.length) {
    byId('notice').textContent = warning;
    return;
  }
  byId('backup').hidden = false;
  const field = byId('code');
  const choice = byId('choice');
  const feedback = byId('feedback');
  saves.forEach((files, i) => {
    choice.add(new Option('備份 ' + (i + 1) + '（' + Object.keys(files).length + ' 個檔案）', String(i)));
  });
  choice.hidden = saves.length === 1;
  function show() {
    const files = saves[choice.selectedIndex];
    const partial = !files['veil_echo.cfg'] || !files['campaign.cfg'];
    byId('notice').textContent = (partial ? '找到部分進度，仍可複製保留。' : '找到這台裝置上的舊進度。') +
      (saves.length > 1 ? '有多份備份，請逐一複製。' : '') + warning;
    field.value = 'CV1.' + btoa(JSON.stringify({schema:1, files}));
    feedback.textContent = '';
  }
  choice.addEventListener('change', show);
  show();
  byId('copy').addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(field.value);
      feedback.textContent = '已複製，請貼到備忘錄保存。';
    } catch {
      field.focus();
      field.select();
      field.setSelectionRange(0, field.value.length);
      feedback.textContent = '已選取整段，請長按並選「複製」。';
    }
  });
})();

