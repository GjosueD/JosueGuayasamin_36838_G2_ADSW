import { initializeApp } from 'firebase/app';
import { connectAuthEmulator, getAuth } from 'firebase/auth';
import { connectFirestoreEmulator, getFirestore } from 'firebase/firestore';

export const local = import.meta.env.VITE_SGA_LOCAL !== 'false';
const configuradas = import.meta.glob('./firebase-config.js', {eager:true, import:'firebaseConfig'});
const opciones = local
  ? {apiKey:'demo-api-key', projectId:'demo-ironbody', appId:'1:123456789:web:1234567890abcdef'}
  : configuradas['./firebase-config.js'];
if (!opciones) throw new Error('Copia config/firebase-config.example.js a config/firebase-config.js.');
const app = initializeApp(opciones);
export const auth = getAuth(app);
export const db = getFirestore(app);
if (local) {
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', {disableWarnings:true});
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
}
