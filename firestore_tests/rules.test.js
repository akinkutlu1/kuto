// firestore.rules testleri. Çalıştırmak için (Java 11+ gerekir):
//   cd firestore_tests && npm install
//   firebase emulators:exec --only firestore --project demo-kuto "npm --prefix firestore_tests test"
// (komut proje kökünden çalıştırılır; demo- projesi gerçek veriye dokunmaz)
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, getDocs, collection, deleteDoc } from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-kuto',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'admins/boss'), { since: 1 });
    await setDoc(doc(db, 'users/bob'), { avatar: 'kuto' });
    await setDoc(doc(db, 'users/bob/sentence_progress/last'), { en_lastIndex: 3 });
    await setDoc(doc(db, 'waiting_list/bob'), { status: 'pending' });
    await setDoc(doc(db, 'game_scores/bob'), { name: 'B***', best_scores: 9 });
    await setDoc(doc(db, 'verb_scores/bob'), { highScore: 4 });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

test('kullanıcı yalnızca kendi verisine erişir', async () => {
  await assertSucceeds(getDoc(doc(as('bob'), 'users/bob')));
  await assertSucceeds(setDoc(doc(as('bob'), 'users/bob'), { avatar: 'kuto_king' }));
  await assertSucceeds(getDoc(doc(as('bob'), 'users/bob/sentence_progress/last')));
  await assertFails(getDoc(doc(as('eve'), 'users/bob')));
  await assertFails(setDoc(doc(as('eve'), 'users/bob'), { avatar: 'x' }));
  await assertFails(getDoc(doc(as('eve'), 'users/bob/sentence_progress/last')));
  await assertFails(getDocs(collection(as('eve'), 'users')));
  await assertFails(getDoc(doc(anon(), 'users/bob')));
});

test('yönetici listesi okunamaz ve yazılamaz', async () => {
  await assertSucceeds(getDoc(doc(as('boss'), 'admins/boss')));
  await assertSucceeds(getDoc(doc(as('eve'), 'admins/eve'))); // yok ama sorulabilir
  await assertFails(getDoc(doc(as('eve'), 'admins/boss')));
  await assertFails(getDocs(collection(as('eve'), 'admins')));
  await assertFails(setDoc(doc(as('eve'), 'admins/eve'), { since: 1 }));
});

test('bekleme listesi: kendini onaylayamazsın, yönetici onaylar', async () => {
  await assertSucceeds(getDoc(doc(as('bob'), 'waiting_list/bob')));
  await assertFails(setDoc(doc(as('bob'), 'waiting_list/bob'), { status: 'approved' }, { merge: true }));
  await assertFails(setDoc(doc(as('eve'), 'waiting_list/eve'), { status: 'approved' }));
  await assertSucceeds(setDoc(doc(as('eve'), 'waiting_list/eve'), { status: 'pending' }));
  await assertFails(getDoc(doc(as('eve'), 'waiting_list/bob')));
  await assertFails(getDocs(collection(as('eve'), 'waiting_list')));
  await assertSucceeds(getDocs(collection(as('boss'), 'waiting_list')));
  await assertSucceeds(setDoc(doc(as('boss'), 'waiting_list/bob'), { status: 'approved' }, { merge: true }));
});

test('skorlar: herkes okur, yalnızca sahibi yazar', async () => {
  await assertSucceeds(getDocs(collection(as('eve'), 'game_scores')));
  await assertFails(getDocs(collection(anon(), 'game_scores')));
  await assertSucceeds(setDoc(doc(as('bob'), 'game_scores/bob'), { name: 'B***', best_scores: 12 }, { merge: true }));
  await assertSucceeds(setDoc(doc(as('bob'), 'game_scores/bob'), { best_scores: 13 }, { merge: true }));
  await assertFails(setDoc(doc(as('eve'), 'game_scores/bob'), { best_scores: 0 }, { merge: true }));
  await assertFails(setDoc(doc(as('bob'), 'game_scores/bob'), { name: 'x'.repeat(41) }, { merge: true }));
  await assertFails(deleteDoc(doc(as('eve'), 'game_scores/bob')));
  await assertSucceeds(getDoc(doc(as('bob'), 'verb_scores/bob')));
  await assertFails(getDoc(doc(as('eve'), 'verb_scores/bob')));
});

test('tanımsız koleksiyonlar kapalı', async () => {
  await assertFails(setDoc(doc(as('bob'), 'anything/x'), { a: 1 }));
  await assertFails(getDoc(doc(as('bob'), 'anything/x')));
});
