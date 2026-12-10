import {
  collection, doc, getDoc, limit, onSnapshot, orderBy, query,
  runTransaction, serverTimestamp, where,
} from 'firebase/firestore';
import { franjaGuayaquil } from '../models/aforo.js';
import { evaluarTransicion } from '../services/control_presencia.js';

export class RepositorioSGA {
  constructor(db) {
    this.db = db;
    this.config = doc(db, 'configuracion/general');
    this.aforo = doc(db, 'aforo_actual/area_musculacion');
  }

  async rol(uid) {
    return (await getDoc(doc(this.db, 'roles', uid))).data()?.rol;
  }

  observar(actualizar, error) {
    const escucharDoc = (ref, clave) => onSnapshot(ref,
      snapshot => actualizar(clave, snapshot.data()), error);
    const escucharColeccion = (ref, clave) => onSnapshot(ref, snapshot =>
      actualizar(clave, snapshot.docs.map(d => ({uid:d.id, ...d.data()}))), error);
    const cerrar = [
      escucharDoc(this.config, 'config'),
      escucharDoc(this.aforo, 'aforo'),
      escucharColeccion(query(collection(this.db, 'sesiones'),
        where('estado', 'in', ['musculacion','clase'])), 'sesiones'),
      escucharColeccion(query(collection(this.db, 'consentimientos'),
        where('estado', 'in', ['Revocado','Rechazado'])), 'excluidos'),
      escucharColeccion(query(collection(this.db, 'historial_franjas'),
        orderBy('actualizadoEn', 'desc'), limit(7)), 'historial'),
      escucharColeccion(query(collection(this.db, 'presencias'),
        orderBy('registradoEn','desc'), limit(10)), 'auditoria'),
    ];
    return () => cerrar.forEach(detener => detener());
  }

  transicion(uid, entradaEsperada, demo = false) {
    const sesionRef = doc(this.db, 'sesiones', uid);
    const consentimientoRef = doc(this.db, 'consentimientos', uid);
    const eventoId = `${uid}:${doc(collection(this.db, 'presencias')).id}`;
    const eventoRef = doc(this.db, 'presencias', eventoId);
    return runTransaction(this.db, async tx => {
      const s = (await tx.get(sesionRef)).data();
      if (!s || s.entradaId !== entradaEsperada || s.estado === 'cerrada') return null;
      const consentimiento = (await tx.get(consentimientoRef)).data();
      if (consentimiento?.estado !== 'Otorgado') return null;
      const config = (await tx.get(this.config)).data();
      const ahora = Date.now();
      const cambio = evaluarTransicion(s, config, ahora, demo);
      if (!cambio || cambio.fechaMs < consentimiento.fechaMs) return null;
      const {tipo, fechaMs, relojDemoMs, delta, siguiente} = cambio;
      if (delta !== 0) {
        const aforo = (await tx.get(this.aforo)).data();
        const franja = franjaGuayaquil(ahora);
        const muestra = {cantidad:aforo.cantidad + delta, actualizadoEn:serverTimestamp()};
        if (muestra.cantidad < 0) throw new Error('Conteo inconsistente');
        tx.set(this.aforo, {...muestra, franja});
        tx.set(doc(this.db, 'historial_franjas', franja), muestra);
      }
      tx.set(sesionRef, {...siguiente, ultimoEventoId:eventoId});
      tx.set(eventoRef, {clienteId:uid, periodo:consentimiento.decisionId, tipo, fechaMs,
        rssi:null, diferido:false, resultado:'aplicado', relojDemoMs,
        reservaInicioMs:null, reservaFinMs:null, registradoEn:serverTimestamp()});
      return tipo;
    });
  }
}
