'use strict';

const state = { products: [], today: '', ready: false, exitId: null };
const $ = (selector) => document.querySelector(selector);
const escapeHtml = (value) => String(value ?? '').replace(/[&<>"']/g, (char) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char]);
const number = (value) => new Intl.NumberFormat('es-MX').format(Number(value) || 0);
let toastTimer;

async function api(path, options = {}) {
  const response = await fetch(path, { ...options, headers: { 'Content-Type': 'application/json', ...(options.headers || {}) } });
  let data;
  try { data = await response.json(); } catch { throw new Error('No se pudo interpretar la respuesta del servidor.'); }
  if (!response.ok) throw new Error(data.error || 'Ocurrió un error al procesar la solicitud.');
  return data;
}
function notify(message, isError = false) {
  const toast = $('#toast');
  toast.textContent = message;
  toast.className = `show${isError ? ' error' : ''}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { toast.className = ''; }, 4500);
}
function dateLabel(value, options = { day: 'numeric', month: 'short', year: 'numeric' }) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(value));
  if (!match) return String(value || '—');
  const date = new Date(Number(match[1]), Number(match[2]) - 1, Number(match[3]), 12);
  return new Intl.DateTimeFormat('es-MX', options).format(date);
}
function classification(product) {
  const d = Number(product.days);
  const known = { VENCIDO: ['expired', 'Vencido'], 'VENCE HOY': ['today', 'Vence hoy'], URGENTE: ['urgent', 'Urgente'], PROXIMO: ['soon', 'Próximo'], PRÓXIMO: ['soon', 'Próximo'], VIGENTE: ['fresh', 'Vigente'] };
  const defined = known[String(product.status || '').toLocaleUpperCase('es')];
  if (defined) {
    const detail = d < 0 ? `Venció hace ${number(-d)} ${d === -1 ? 'día' : 'días'}` : d === 0 ? 'Vence hoy' : `Quedan ${number(d)} ${d === 1 ? 'día' : 'días'}`;
    return { key: defined[0], label: defined[1], detail };
  }
  if (d < 0) return { key: 'expired', label: 'Vencido', detail: `Venció hace ${number(-d)} ${d === -1 ? 'día' : 'días'}` };
  if (d === 0) return { key: 'today', label: 'Vence hoy', detail: 'Vence hoy' };
  if (d <= 3) return { key: 'urgent', label: 'Urgente', detail: `Quedan ${number(d)} ${d === 1 ? 'día' : 'días'}` };
  if (d <= 7) return { key: 'soon', label: 'Próximo', detail: `Quedan ${number(d)} días` };
  return { key: 'fresh', label: 'Vigente', detail: `Quedan ${number(d)} días` };
}
async function refresh() {
  const data = await api('/api/inventory');
  state.products = Array.isArray(data.products) ? data.products.slice().sort((a, b) => Number(a.days) - Number(b.days)) : [];
  state.today = data.today;
  state.ready = true;
  const summary = data.summary || {};
  $('#today').textContent = dateLabel(data.today, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
  $('#stat-lots').textContent = number(summary.total_lots);
  $('#stat-units').textContent = number(summary.total_units);
  $('#stat-expiring').textContent = number(summary.expiring_units);
  $('#stat-expired').textContent = number(summary.expired_units);
  $('#urgent-count').textContent = number(summary.urgent_lots);
  const urgent = Number(summary.urgent_lots) || 0;
  const expired = Number(summary.expired_units) || 0;
  $('#insight-text').textContent = !state.products.length ? 'Agrega tus productos para descubrir cuáles necesitan atención primero.' : expired > 0 ? `Tienes ${number(expired)} ${expired === 1 ? 'unidad vencida' : 'unidades vencidas'}. Revísalas cuanto antes.` : urgent > 0 ? `${number(urgent)} ${urgent === 1 ? 'lote necesita' : 'lotes necesitan'} atención pronto. Comienza por los primeros de la lista.` : 'Todo va en orden. Sigue revisando tu inventario para anticiparte.';
  renderInventory();
  window.productViewer3D.update(state.products);
}
function renderInventory() {
  const query = $('#search').value.trim().toLocaleLowerCase('es');
  const filter = $('#filter').value;
  const products = state.products.filter((p) => {
    const type = classification(p).key;
    const searchMatch = `${p.name} ${p.category}`.toLocaleLowerCase('es').includes(query);
    return searchMatch && (filter === 'all' || (filter === 'alert' ? type !== 'fresh' : type === filter));
  });
  $('#lot-count').textContent = `${number(products.length)} ${products.length === 1 ? 'LOTE' : 'LOTES'}`;
  const content = $('#inventory-content');
  if (!state.products.length) {
    content.innerHTML = `<div class="empty"><div class="empty-icon"><svg><use href="#i-box"/></svg></div><h3>Tu inventario empieza aquí</h3><p>Agrega tu primer lote o carga algunos ejemplos para explorar el sistema.</p><div class="empty-actions"><button class="button primary" data-open-add><svg><use href="#i-plus"/></svg> Agregar producto</button><button class="button secondary" data-demo>Agregar ejemplos</button></div></div>`;
    return;
  }
  if (!products.length) {
    content.innerHTML = '<div class="empty"><div class="empty-icon"><svg><use href="#i-search"/></svg></div><h3>Sin resultados por aquí</h3><p>Prueba con otra búsqueda o cambia el filtro para ver más productos.</p></div>';
    return;
  }
  content.innerHTML = `<div class="table-head"><span>PRODUCTO</span><span>VENCIMIENTO</span><span>CANTIDAD</span><span>ESTADO</span><span></span></div>${products.map((p) => {
    const status = classification(p);
    const initial = Array.from(String(p.name || '?').trim())[0] || '?';
    return `<article class="product-row"><div class="product-name"><span class="product-avatar">${escapeHtml(initial.toLocaleUpperCase('es'))}</span><div><strong>${escapeHtml(p.name)}</strong><small>${escapeHtml(p.category)}</small></div></div><div class="date-cell">${escapeHtml(dateLabel(p.expiry))}<small>${escapeHtml(status.detail)}</small></div><div class="quantity-cell">${number(p.quantity)} ${Number(p.quantity) === 1 ? 'unidad' : 'unidades'}</div><div><span class="status ${status.key}" title="${escapeHtml(p.recommendation || status.detail)}">${status.label}</span></div><div class="row-actions"><button class="icon-button exit" data-id="${escapeHtml(p.id)}" title="Registrar salida" aria-label="Registrar salida de ${escapeHtml(p.name)}"><svg><use href="#i-out"/></svg></button><button class="icon-button delete" data-id="${escapeHtml(p.id)}" title="Eliminar lote" aria-label="Eliminar lote de ${escapeHtml(p.name)}"><svg><use href="#i-trash"/></svg></button></div>${p.recommendation ? `<div class="product-advice"><span>✳</span> ${escapeHtml(p.recommendation)}</div>` : ''}</article>`;
  }).join('')}`;
}
function openProduct() {
  $('#product-form').reset();
  $('#product-dialog').showModal();
}
document.addEventListener('click', async (event) => {
  if (event.target.closest('[data-open-add]')) { openProduct(); return; }
  const close = event.target.closest('.close-dialog');
  if (close) { close.closest('dialog').close(); return; }
  const demo = event.target.closest('[data-demo]');
  if (demo) {
    document.querySelectorAll('[data-demo]').forEach((button) => { button.disabled = true; });
    try {
      const result = await api('/api/demo', { method: 'POST', body: '{}' });
      await refresh();
      notify(result.demo_added ? `Se agregaron ${number(result.demo_added)} ejemplos; ${number(result.demo_existing)} ya estaban en el inventario.` : 'Todos los ejemplos ya están en tu inventario.');
    } catch (error) { notify(error.message, true); }
    finally { document.querySelectorAll('[data-demo]').forEach((button) => { button.disabled = false; }); }
    return;
  }
  const exit = event.target.closest('.exit');
  if (exit) {
    const product = state.products.find((p) => String(p.id) === exit.dataset.id);
    if (!product) return;
    state.exitId = product.id;
    $('#exit-form').reset();
    $('#exit-form [name="quantity"]').max = product.quantity;
    $('#exit-description').textContent = `${product.name} · ${number(product.quantity)} ${Number(product.quantity) === 1 ? 'unidad disponible' : 'unidades disponibles'}`;
    $('#exit-dialog').showModal();
    return;
  }
  const remove = event.target.closest('.delete');
  if (remove) {
    const product = state.products.find((p) => String(p.id) === remove.dataset.id);
    if (!product || !window.confirm(`¿Eliminar el lote de ${product.name} con vencimiento ${dateLabel(product.expiry)}? Esta acción no se puede deshacer.`)) return;
    remove.disabled = true;
    try { await api(`/api/products/${encodeURIComponent(product.id)}`, { method: 'DELETE' }); await refresh(); notify('Lote eliminado del inventario.'); }
    catch (error) { notify(error.message, true); remove.disabled = false; }
  }
});
$('#product-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const form = event.currentTarget;
  const values = new FormData(form);
  const name = String(values.get('name')).trim();
  const category = String(values.get('category')).trim();
  if (!name || !category) { notify('Escribe el nombre y la categoría del producto.', true); return; }
  const button = form.querySelector('[type="submit"]');
  button.disabled = true;
  try {
    await api('/api/products', { method: 'POST', body: JSON.stringify({ name, category, quantity: Number(values.get('quantity')), expiry: values.get('expiry') }) });
    $('#product-dialog').close();
    await refresh();
    notify('Producto agregado a tu inventario.');
  } catch (error) { notify(error.message, true); }
  finally { button.disabled = false; }
});
$('#exit-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const form = event.currentTarget;
  const button = form.querySelector('[type="submit"]');
  button.disabled = true;
  try {
    await api('/api/exit', { method: 'POST', body: JSON.stringify({ id: state.exitId, quantity: Number(new FormData(form).get('quantity')) }) });
    $('#exit-dialog').close();
    await refresh();
    notify('Salida registrada correctamente.');
  } catch (error) { notify(error.message, true); }
  finally { button.disabled = false; }
});
$('#search').addEventListener('input', renderInventory);
$('#filter').addEventListener('change', renderInventory);
refresh().catch((error) => {
  $('#inventory-content').innerHTML = '<div class="empty"><div class="empty-icon"><svg><use href="#i-alert"/></svg></div><h3>No pudimos conectar</h3><p>Comprueba que el servidor esté en marcha y vuelve a cargar la página.</p><button class="button secondary" onclick="location.reload()">Reintentar</button></div>';
  notify(error.message, true);
});
