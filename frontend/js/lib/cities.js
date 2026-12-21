/**
 * City Search and Autocomplete Controller
 */

function setupCityAutocomplete(inputElementId, dropdownElementId, onSelectCallback) {
  const input = document.getElementById(inputElementId);
  const dropdown = document.getElementById(dropdownElementId);
  let debounceTimeout = null;

  if (!input || !dropdown) return;

  input.addEventListener("input", function() {
    clearTimeout(debounceTimeout);
    const query = this.value.trim();

    dropdown.style.display = "none";
    if (query.length < 2) {
      return;
    }

    debounceTimeout = setTimeout(async () => {
      try {
        const response = await fetch(`/api/cities?q=${encodeURIComponent(query)}`);
        if (!response.ok) throw new Error("City search unavailable");
        const cities = await response.json();
        if (input.value.trim() !== query || !input.isConnected) return;

        if (cities.length === 0) {
          dropdown.innerHTML = `<div class="autocomplete-item" style="color:var(--text-muted);">No cities found</div>`;
          dropdown.style.display = "block";
          return;
        }

        dropdown.innerHTML = "";
        cities.forEach(city => {
          const item = document.createElement("button");
          item.type = "button";
          item.className = "autocomplete-item";
          const name = document.createElement("strong");
          name.textContent = city.name;
          const coords = document.createElement("small");
          coords.textContent = ` (${city.lat.toFixed(2)}°, ${city.lon.toFixed(2)}°)`;
          item.append(name, `, ${[city.state, city.country].filter(Boolean).join(", ")}`, coords);
          item.addEventListener("click", () => {
            input.value = `${city.name}, ${city.country}`;
            dropdown.style.display = "none";
            if (onSelectCallback) {
              onSelectCallback(city);
            }
          });
          dropdown.appendChild(item);
        });

        dropdown.style.display = "block";
      } catch (err) {
        if (input.value.trim() !== query) return;
        dropdown.textContent = "City search unavailable. Enter coordinates below.";
        dropdown.style.display = "block";
      }
    }, 200);
  });

  input.addEventListener("keydown", event => {
    if (event.key === "ArrowDown" && dropdown.style.display === "block") {
      event.preventDefault();
      dropdown.querySelector("button")?.focus();
    }
  });
  dropdown.addEventListener("keydown", event => {
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault();
      const next = event.key === "ArrowDown" ? event.target.nextElementSibling : event.target.previousElementSibling;
      (next || input).focus();
    } else if (event.key === "Escape") {
      event.preventDefault();
      dropdown.style.display = "none";
      input.focus();
    }
  });

  // Close dropdown on click outside
  document.addEventListener("click", function(e) {
    if (!input.contains(e.target) && !dropdown.contains(e.target)) {
      dropdown.style.display = "none";
    }
  });
}
