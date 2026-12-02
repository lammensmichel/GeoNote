// Formulaire de liste d'attente : POST {api}/waitlist.
// Les textes viennent des attributs data-msg-* du formulaire (une page par langue).
(function () {
  'use strict';

  var form = document.getElementById('waitlist-form');
  if (!form) return;

  var status = document.getElementById('waitlist-status');
  var button = form.querySelector('button[type="submit"]');
  var meta = document.querySelector('meta[name="geonote-api"]');
  var api = (meta && meta.getAttribute('content')) || '/api/v1';
  var locale = (document.documentElement.lang || 'fr').slice(0, 2);

  function msg(key) {
    return form.getAttribute('data-msg-' + key) || '';
  }

  function show(text, ok) {
    status.textContent = text;
    status.className = 'status ' + (ok ? 'ok' : 'err');
  }

  form.addEventListener('submit', function (event) {
    event.preventDefault();

    var email = form.elements.email.value.trim();
    var city = form.elements.city;
    if (!email || !form.elements.email.checkValidity()) {
      show(msg('email'), false);
      form.elements.email.focus();
      return;
    }
    if (!city.value) {
      show(msg('city'), false);
      city.focus();
      return;
    }
    if (!form.elements.age.checked) {
      show(msg('age'), false);
      form.elements.age.focus();
      return;
    }
    if (!form.elements.consent.checked) {
      show(msg('consent'), false);
      form.elements.consent.focus();
      return;
    }

    var cityLabel = city.options[city.selectedIndex].text;
    button.disabled = true;
    status.textContent = '';

    fetch(api + '/waitlist', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: email,
        city: city.value,
        locale: locale,
        accept_privacy: true,
        website: form.elements.website.value
      })
    }).then(function (res) {
      if (res.status === 202) {
        var done = city.value === 'autre' ? msg('done-other') : msg('done').replace('{city}', cityLabel);
        form.reset();
        show(done, true);
        return;
      }
      if (res.status === 429) {
        show(msg('rate'), false);
        return;
      }
      if (res.status === 400) {
        return res.json().then(function (body) {
          var fields = (body && body.error && body.error.fields) || {};
          show(fields.email ? msg('email') : msg('error'), false);
        }, function () {
          show(msg('error'), false);
        });
      }
      show(msg('error'), false);
    }).catch(function () {
      show(msg('error'), false);
    }).then(function () {
      button.disabled = false;
    });
  });
})();
