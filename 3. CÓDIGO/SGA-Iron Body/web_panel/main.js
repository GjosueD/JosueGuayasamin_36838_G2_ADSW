import 'bootstrap/dist/css/bootstrap.min.css';
import './views/panel.css';
import { auth, db, local } from './config/firebase.js';
import { RepositorioSGA } from './repositories/repositorio_sga.js';
import { PanelAforoAdmin } from './controllers/panel_aforo_admin.js';
import { VistaPanel } from './views/vista_panel.js';

new PanelAforoAdmin(auth, new RepositorioSGA(db), new VistaPanel(local)).iniciar();
