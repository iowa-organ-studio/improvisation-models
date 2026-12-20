const ALLOWED_COLLECTION = /^[A-Za-z0-9_-]+$/;

function showError(message) {
    const container = document.getElementById("collection-container");
    container.textContent = "";
    const p = document.createElement("p");
    p.style.cssText = "text-align:center;padding:24px;";
    p.textContent = message + " ";
    const a = document.createElement("a");
    a.href = "models.html?instrument=keyboard";
    a.textContent = "Back to all models";
    p.append(a);
    container.append(p);
}

async function init() {

    const params = new URLSearchParams(window.location.search);

    const collection = params.get("collection");

    if (!collection || !ALLOWED_COLLECTION.test(collection)) {
        showError("No collection was specified.");
        return;
    }

    const url =
        `sublandings/${collection}/${collection.toLowerCase()}.json`;

    let data;

    try {
        const response = await fetch(url);

        if (!response.ok) {
            throw new Error(`HTTP ${response.status} for ${url}`);
        }

        data = await response.json();
    } catch (err) {
        console.error(err);
        showError("Sorry, that collection could not be loaded.");
        return;
    }

    const container = document.getElementById("collection-container");

    // Header card + variation cards, built once.
    let html = `
        <div class="model-card collection-header">
            <div class="model-left">
                <h2>${data.title}</h2>
                <p>${data.description}</p>
            </div>
            <div class="model-right">
                <img class="music-image" src="${data.heroMusicImage}">
                <img class="composer-image" src="${data.heroComposerImage}">
            </div>
        </div>
    `;

    data.items.forEach(item => {
        html += `
            <a class="model-card sub-item"
               href="trainer.html?model=${item.model}">
                <div class="model-left">
                    <h2>${item.title}</h2>
                    <p>${item.description || ""}</p>
                    <div class="launch-button">Start Training →</div>
                </div>
                <div class="model-right">
                    <img class="music-image" src="${item.musicImage}">
                </div>
            </a>
        `;
    });

    container.innerHTML = html;
}

init();
