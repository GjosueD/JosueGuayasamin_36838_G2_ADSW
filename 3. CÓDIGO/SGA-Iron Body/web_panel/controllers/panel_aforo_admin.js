import { onAuthStateChanged, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { calcularAforo } from '../models/aforo.js';
import { ControlPresenciaBLE } from '../services/control_presencia.js';

export class PanelAforoAdmin {
  constructor(auth, repo, vista) {
    this.auth = auth;
    this.repo = repo;
    this.vista = vista;
    this.control = new ControlPresenciaBLE(repo);
    this.datos = {};
    this.ciclo = 0;
  }

  iniciar() {
    this.vista.eventos({
      entrar: (email, clave) => this.entrar(email, clave),
      salir: () => signOut(this.auth),
      reconciliar: () => this.operar(async () => {
        const cantidad = await this.control.reconciliar(this.datos.sesiones ?? []);
        return cantidad === 1 ? 'Se aplicó 1 transición.' : `Se aplicaron ${cantidad} transiciones.`;
      }),
      simular: uid => this.operar(async () => {
        const s = this.datos.sesiones?.find(sesion => sesion.uid === uid);
        const resultado = s && await this.repo.transicion(uid, s.entradaId, true);
        return resultado ? 'Se registró la salida inferida.' : 'La sesión no tiene una inferencia pendiente.';
      }),
    });
    const detenerAuth = onAuthStateChanged(this.auth, usuario => this.cambiarSesion(usuario));
    window.addEventListener('pagehide', () => {this.detener?.(); detenerAuth();}, {once:true});
  }

  async entrar(email, clave) {
    this.vista.accesoOcupado(true);
    try {
      await signInWithEmailAndPassword(this.auth, email, clave);
    } catch (_) {
      this.vista.mensaje('Revisa las credenciales y que Firebase esté disponible.', true);
    } finally {
      this.vista.accesoOcupado(false);
    }
  }

  async cambiarSesion(usuario) {
    const ciclo = ++this.ciclo;
    this.detener?.();
    this.datos = {};
    this.vista.entrada();
    if (!usuario) return;
    try {
      const rol = await this.repo.rol(usuario.uid);
      if (ciclo !== this.ciclo) return;
      if (!['gerente','recepcionista'].includes(rol)) {
        await signOut(this.auth);
        this.vista.mensaje('El acceso al panel requiere un rol administrativo.', true);
        return;
      }
      this.vista.panel(rol);
      this.detener = this.repo.observar((clave, valor) => {
        this.datos[clave] = valor;
        const {aforo, config} = this.datos;
        this.vista.actualizar(this.datos, aforo && config ? calcularAforo(aforo.cantidad, config) : null);
      }, error => this.vista.mensaje(`Firestore: ${error.message}`, true));
    } catch (error) {
      if (ciclo === this.ciclo) this.vista.mensaje(error.message, true);
    }
  }

  async operar(accion) {
    this.vista.operacion(true);
    try {
      this.vista.mensaje(await accion());
    } catch (error) {
      this.vista.mensaje(error.message, true);
    } finally {
      this.vista.operacion(false);
    }
  }
}
