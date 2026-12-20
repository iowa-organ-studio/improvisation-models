
async function init() {
  const container = document.querySelector('.models-container');
  let data;

  try {
    const response = await fetch('landing/models.json');

    if (!response.ok) {
      throw new Error(`HTTP ${response.status} loading landing/models.json`);
    }

    data = await response.json();
  } catch (err) {
    console.error(err);
    container.textContent = 'Sorry, the list of models could not be loaded. Please refresh the page.';
    container.style.cssText = 'text-align:center;padding:24px;';
    return;
  }

  const params = new URLSearchParams(window.location.search);
  const instrument = params.get('instrument') === 'keyboard' ? 'keyboard' : 'organ';

  const heading = document.getElementById('pageHeading');
  if (heading) {
    heading.textContent = instrument === 'keyboard'
      ? 'Keyboard Models for Improvisation'
      : 'Organ Models for Improvisation';
  }

  let html = '';

  data.models.filter(item => item.instrument === instrument).forEach(item => {
    let href;
    let buttonText;

    if (item.type === 'external') {
      href = item.url;
      buttonText = 'Open Trainer →';
    } else if (item.type === 'collection') {
      href = `sublanding.html?collection=${item.collection}`;
      buttonText = 'Choose Variation →';
    } else {
      href = `trainer.html?model=${item.model}`;
      buttonText = 'Start Training →';
    }

    html += `
      <a class="model-card" href="${href}">
        <div class="model-left">
          <h2>${item.title}</h2>
          <p>${item.description}</p>
          <div class="launch-button">
            ${buttonText}
          </div>
        </div>

        <div class="model-right">
          <img class="music-image"
               src="${item.musicImage}"
               alt="">

          <img class="composer-image"
               src="${item.composerImage}"
               alt="">
        </div>
      </a>
    `;
  });

  container.innerHTML = html;
}

init();
