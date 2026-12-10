import { horaLocal } from '../models/aforo.js';

const $ = id => document.getElementById(id);
const tipos = {entrada:'Entrada',salida:'Salida',inferida:'Salida inferida',
  inicioClase:'Inicio de clase',finGracia:'Fin de gracia'};

function nodo(tag, contenido, clase) {
  const elemento = document.createElement(tag);
  if (clase) elemento.className = clase;
  if (contenido != null) elemento.textContent = contenido;
  return elemento;
}

export class VistaPanel {
  constructor(local) {
    this.local = local;
    this.ocupada = false;
    $('cuentas-demo').hidden = !local;
    $('accion-col').hidden = !local;
  }

  eventos(acciones) {
    this.acciones = acciones;
    $('entrar').disabled = false;
    $('form-acceso').addEventListener('submit', e => {
      e.preventDefault();
      acciones.entrar($('correo').value.trim(), $('clave').value);
    });
    $('salir').addEventListener('click', acciones.salir);
    $('reconciliar').addEventListener('click', acciones.reconciliar);
    $('cuentas-demo').addEventListener('click', ({target}) => {
      const demo = target.closest('[data-demo]')?.dataset.demo;
      if (demo) acciones.entrar(`${demo}@ironbody.test`, 'IronBodyDemo0');
    });
  }

  accesoOcupado(ocupado) {
    for (const btn of $('acceso').querySelectorAll('button')) btn.disabled = ocupado;
  }

  entrada() {
    $('panel').hidden = true;
    $('acceso').hidden = false;
    $('clave').value = '';
  }

  panel(rol) {
    $('acceso').hidden = true;
    $('panel').hidden = false;
    $('rol').textContent = rol === 'gerente' ? 'Gerencia' : 'Recepción';
    $('actualizado').textContent = 'Esperando datos de Firestore';
    $('feedback').textContent = '';
    for (const id of ['aforo','estado','clases','excluidos']) $(id).textContent = '—';
    $('porcentaje').textContent = '';
    $('reconciliar').disabled = true;
    for (const id of ['sesiones','historial','auditoria']) $(id).replaceChildren();
  }

  mensaje(texto, error = false) {
    const linea = $($('panel').hidden ? 'error-acceso' : 'feedback');
    linea.textContent = texto;
    linea.classList.toggle('error', error);
  }

  operacion(ocupada) {
    this.ocupada = ocupada;
    $('reconciliar').disabled = ocupada;
    for (const btn of $('sesiones').querySelectorAll('button')) btn.disabled = ocupada;
  }

  actualizar(datos, aforo) {
    if (aforo) {
      $('aforo').textContent = `${aforo.cantidad}/${aforo.capacidad}`;
      $('porcentaje').textContent = `${Math.round(aforo.porcentaje)} % de ocupación`;
      $('estado').textContent = aforo.estado;
      $('estado').className = `estado-${aforo.estado.toLowerCase()}`;
      const marca = datos.aforo.actualizadoEn?.toMillis();
      $('actualizado').textContent = marca ? `Actualizado a las ${horaLocal(marca)} · Guayaquil` : 'En vivo · sin cambios registrados';
    }
    if (datos.sesiones) {
      $('clases').textContent = datos.sesiones.filter(s => s.estado === 'clase').length;
      this.sesiones(datos.sesiones.filter(s => s.estado === 'musculacion'));
      $('reconciliar').disabled = this.ocupada || !aforo;
    }
    if (datos.excluidos) $('excluidos').textContent = datos.excluidos.length;
    if (datos.historial && aforo) this.historial(datos.historial, aforo.capacidad);
    if (datos.auditoria) this.auditoria(datos.auditoria);
  }

  sesiones(sesiones) {
    const cuerpo = $('sesiones');
    cuerpo.replaceChildren();
    if (!sesiones.length) {
      const fila = cuerpo.insertRow();
      const celda = fila.insertCell();
      celda.colSpan = this.local ? 4 : 3;
      celda.textContent = 'Sin sesiones activas en musculación.';
      return;
    }
    for (const s of sesiones) {
      const fila = cuerpo.insertRow();
      fila.insertCell().textContent = s.uid;
      fila.insertCell().textContent = horaLocal(s.entradaMs);
      fila.insertCell().textContent = horaLocal(s.desdeConteoMs);
      if (this.local) {
        const boton = nodo('button', 'Simular > 3 h', 'btn btn-sm btn-outline-warning');
        boton.type = 'button';
        boton.disabled = this.ocupada;
        boton.onclick = () => this.acciones.simular(s.uid);
        fila.insertCell().append(boton);
      }
    }
  }

  historial(muestras, capacidad) {
    const grafico = $('historial');
    grafico.replaceChildren();
    if (!muestras.length) {
      grafico.append(nodo('p', 'Sin franjas con cambios de aforo.', 'text-secondary'));
    }
    for (const m of [...muestras].reverse()) {
      const col = nodo('div', null, 'columna-hora');
      const barra = nodo('div', null, 'barra-hora');
      barra.style.height = `${Math.max(4, 88 * Math.min(1, m.cantidad / capacidad))}px`;
      col.title = `${m.uid} · ${m.cantidad} personas`;
      col.append(nodo('span', m.cantidad), barra, nodo('span', `${m.uid.split('_')[1]}:00`, 'hora'));
      grafico.append(col);
    }
  }

  auditoria(eventos) {
    const lista = $('auditoria');
    lista.replaceChildren();
    if (!eventos.length) lista.append(nodo('li', 'Sin eventos de presencia.', 'text-secondary'));
    for (const e of eventos) {
      const item = nodo('li', null, 'actividad');
      item.append(nodo('strong', tipos[e.tipo]), nodo('br'),
        nodo('small', `${horaLocal(e.fechaMs)} · ${e.diferido ? 'Auditoría offline' : e.resultado}`));
      lista.append(item);
    }
  }
}
