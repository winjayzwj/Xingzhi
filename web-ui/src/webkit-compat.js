// Glisse uses these browser APIs; the mobile deployment target includes iOS 15.0.
if (!Array.prototype.at) {
  Object.defineProperty(Array.prototype, 'at', {
    configurable: true, writable: true,
    value(index) {
      const offset = Math.trunc(Number(index)) || 0;
      const i = offset < 0 ? this.length + offset : offset;
      return i < 0 || i >= this.length ? undefined : this[i];
    }
  });
}
if (typeof document.createElement('dialog').showModal !== 'function') {
  const polyfill = require('dialog-polyfill');
  const createElement = document.createElement.bind(document);
  document.createElement = (name, options) => {
    const element = createElement(name, options);
    if (element.localName === 'dialog') polyfill.registerDialog(element);
    return element;
  };
  document.documentElement.dataset.dialogPolyfill = '';
}
