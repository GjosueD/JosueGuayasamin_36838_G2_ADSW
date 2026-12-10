import 'configuracion.dart';

enum Semaforo { libre, moderado, lleno }

class Aforo {
  const Aforo(this.cantidad, this.configuracion, this.actualizadoEn);
  final int cantidad;
  final Configuracion configuracion;
  final DateTime? actualizadoEn;
  double get porcentaje => 100 * cantidad / configuracion.capacidadMax;
  Semaforo get semaforo {
    if (porcentaje >= configuracion.umbralLleno) return Semaforo.lleno;
    if (porcentaje >= configuracion.umbralModerado) return Semaforo.moderado;
    return Semaforo.libre;
  }
}

typedef MuestraFranja = ({String franja, int cantidad, DateTime actualizadoEn});
