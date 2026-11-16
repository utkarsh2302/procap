{{flutter_js}}
{{flutter_build_config}}

// Draw the app inside #app (phone-sized on wide screens; see index.html) instead of over the whole page.
_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine({ hostElement: document.getElementById('app') });
    await appRunner.runApp();
  },
});
