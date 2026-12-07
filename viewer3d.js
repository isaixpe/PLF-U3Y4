'use strict';

// Galería de imágenes locales. Se conserva el nombre de la API para app.js.
(() => {
  const select = document.querySelector('#viewer-product');
  const meta = document.querySelector('#viewer-meta');
  const image = document.querySelector('#product-image');
  const placeholder = document.querySelector('#image-placeholder');
  const placeholderText = document.querySelector('#placeholder-text');
  const imageName = document.querySelector('#image-name');
  let products = [];
  let requestId = 0;

  function normalizeProductText(value) {
    return String(value || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
  }
  const productImages = [
    [/\b(?:pescado|pescados|fish)\b/, 'fish-solo', 'pescado'],
    [/\b(?:queso|quesos|cheese)\b/, 'cheese-solo', 'queso'],
    [/\b(?:jugo|jugos|zumo|juice)\b|\bbebida de naranja\b/, 'juice-solo', 'jugo'],
    [/\b(?:tomate|tomates|jitomate|jitomates|tomato)\b/, 'tomato-solo', 'tomate'],
    [/\b(?:miel|honey)\b/, 'honey-jars-solo', 'miel'],
    [/\b(?:leche|milk)\b/, 'milk-solo', 'leche'],
    [/\b(?:ensalada|salad)\b/, 'salad', 'ensalada'],
    [/\b(?:huevo|huevos|egg|eggs)\b/, 'eggs-solo', 'huevos'],
    [/\b(?:harina|flour)\b/, 'flour-solo', 'harina'],
    [/\b(?:yogur|yogurt|yoghurt)\b/, 'yogurt', 'yogur'],
    [/\b(?:pan|bread)\b/, 'bread-solo', 'pan'],
    [/\b(?:arroz|rice)\b/, 'rice-solo', 'arroz'],
    [/\b(?:aceite|oil)\b/, 'oil-solo', 'aceite'],
    [/\b(?:mermelada|jam)\b/, 'jam-solo', 'mermelada'],
    [/\b(?:cafe|coffee)\b/, 'coffee-solo', 'café'],
    // Los productos envasados van primero.
    [/\b(?:manzana|manzanas|apple|apples)\b/, 'apple', 'manzana'],
    [/\b(?:platano|platanos|banana|bananas)\b/, 'banana-solo', 'plátano'],
    [/\b(?:brocoli|broccoli)\b/, 'broccoli-solo', 'brócoli'],
    [/\b(?:repollo|repollos|col|cabbage)\b/, 'cabbage-solo', 'repollo'],
    [/\b(?:coliflor|cauliflower)\b/, 'cauliflower-solo', 'coliflor'],
    [/\b(?:cereza|cerezas|cherry|cherries)\b/, 'cherries-solo', 'cerezas'],
    [/\b(?:elote|elotes|maiz|corn)\b/, 'corn-individual', 'elote'],
    [/\b(?:cebolla|cebollas|onion|onions)\b/, 'onion-individual', 'cebolla'],
    [/\b(?:pimiento|pimientos|morron|paprika)\b/, 'paprika-individual', 'pimiento'],
    [/\b(?:limon|limones|lemon|lemons)\b/, 'lemon-fruit', 'limón'],
    [/\b(?:carne|carnes|res|beef)\b/, 'meat-raw-solo', 'carne'],
    [/\b(?:naranja|naranjas|orange|oranges)\b/, 'orange-solo', 'naranja'],
    [/\b(?:pera|peras|pear|pears)\b/, 'pear', 'pera'],
    [/\b(?:pina|pinas|pineapple)\b/, 'pineapple', 'piña'],
    [/\b(?:fresa|fresas|frutilla|strawberry|strawberries)\b/, 'strawberry', 'fresa'],
    [/\b(?:sandia|sandias|watermelon)\b/, 'watermelon-solo', 'sandía']
  ];
  function imageFor(product) {
    const name = normalizeProductText(product?.name);
    const category = normalizeProductText(product?.category);
    const match = productImages.find(([pattern]) => pattern.test(name)) ||
      productImages.find(([pattern]) => pattern.test(category));
    return match ? { path: `images/${match[1]}.jpg`, label: match[2] } : null;
  }

  function render() {
    const product = products.find(p => String(p.id) === select.value);
    const token = ++requestId;
    image.hidden = true;
    image.removeAttribute('src');
    placeholder.hidden = false;
    imageName.textContent = product ? product.name : 'Tu selección aparecerá aquí';
    if (!product) {
      placeholderText.textContent = 'Agrega o selecciona un producto para verlo aquí.';
      meta.textContent = 'Tu galería está lista para comenzar.';
      return;
    }
    const match = imageFor(product);
    if (!match) {
      placeholderText.textContent = 'Aún no hay una imagen para este producto.';
      meta.textContent = 'Imagen no disponible para este producto.';
      return;
    }
    placeholderText.textContent = 'Preparando imagen…';
    meta.textContent = 'Cargando imagen…';
    const loader = new Image();
    loader.onload = () => {
      if (token !== requestId) return;
      image.src = loader.src;
      image.alt = `Imagen ilustrativa de ${match.label}`;
      image.hidden = false;
      placeholder.hidden = true;
      meta.textContent = `Imagen ilustrativa · ${match.label}`;
    };
    loader.onerror = () => {
      if (token !== requestId) return;
      placeholderText.textContent = 'Aún no hay una imagen para este producto.';
      meta.textContent = 'Imagen no disponible para este producto.';
    };
    loader.src = match.path;
  }

  function update(list) {
    const previous = select.value;
    products = Array.isArray(list) ? list : [];
    select.replaceChildren();
    if (!products.length) {
      select.add(new Option('Agrega productos para elegir', ''));
      select.disabled = true;
    } else {
      products.forEach(p => select.add(new Option(`${p.name} · ${p.expiry}`, String(p.id))));
      select.disabled = false;
      if (products.some(p => String(p.id) === previous)) select.value = previous;
    }
    render();
  }
  select.addEventListener('change', render);
  window.productViewer3D = { update };
  render();
})();
