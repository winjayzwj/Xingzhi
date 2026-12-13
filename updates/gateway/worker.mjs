// Keep existing Android clients and the neutral control panel on one store.
export default {
  fetch(request, env) {
    return env.CENTER.fetch(request);
  },
};
