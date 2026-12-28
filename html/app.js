// The page of the storage company: the units of this site, the player's own units and the auctions.
// It only shows what the server sends and asks for changes.
const app = document.getElementById('app')
const S = { labels: {}, sites: {}, data: null, tab: 'mine', confirm: null, busy: false, bids: {} }
let timer = null
let pressed = false // drawing again between press and release would swallow a click

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { store: 'M3 21V8l9-5l9 5v13M7 21V11h10v10M7 14.5h10M7 18h10', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace(/%[sd]/, () => a), S.labels[key] ?? key)
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')
const kilos = (g) => Number(g / 1000).toLocaleString('en-US')
function time(s) {
  if (s >= 86400) return t('ui_days', Math.floor(s / 86400), Math.floor(s % 86400 / 3600))
  if (s >= 3600) return t('ui_hours', Math.floor(s / 3600), Math.floor(s % 3600 / 60))
  return t('ui_minutes', Math.max(1, Math.ceil(s / 60)))
}

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

// One request at a time; afterwards the page is read again.
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  S.confirm = null
  draw()
  const res = await post(name, data)
  if (app.hidden) { S.busy = false; return }
  const again = await post('page')
  if (again.ok) S.data = again
  S.busy = false
  if (res.ok && name === 'bid') delete S.bids[data.id]
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
}
// Other people bid too, so the page follows them.
async function refresh() {
  if (S.busy || pressed || app.hidden) return
  const again = await post('page')
  if (!again.ok || S.busy || pressed || app.hidden) return
  S.data = again
  draw()
}

const button = (cls, text, key, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), 'data-key': key, onclick, disabled: disabled || S.busy }, text)
// The first press asks, the second does it.
function sure(key, cls, text, question, go, disabled) {
  if (S.confirm === key) return button('stop', question, key, go, disabled)
  return button(cls, text, key, () => { S.confirm = key; draw() }, disabled)
}

const size = (u) => t('ui_size', t('size_' + u.size), u.slots, kilos(u.weight))
const place = (u) => { const s = S.sites[u.site] || {}; return `${s.name}, ${s.area}` }
const heading = (title, small, ...right) => h('div', { class: 'top' }, h('div', { class: 'name' }, title, small.map((s) => h('small', {}, s))), ...right)
const route = (u) => button('', t('ui_route'), 'way' + u.id, () => post('waypoint', { site: u.site }))
const help = (text) => h('p', { class: 'help' }, text)

function hereCard(u, d) {
  const right = u.status === 'free' ? h('div', { class: 'price' }, money(u.rent), h('small', {}, t('ui_week', d.days)))
    : h('span', { class: u.mine ? 'chip good' : 'chip' }, t(u.mine ? 'ui_yours' : u.status === 'auction' ? 'ui_in_auction' : 'ui_taken'))
  return h('div', { class: 'card' }, heading(u.id, [size(u)], right),
    u.status === 'free' ? h('div', { class: 'acts' }, sure('rent' + u.id, 'go', t('ui_rent'), t('ui_rent_sure', money(u.rent)), () => act('rent', { id: u.id, price: u.rent }), d.count >= d.max)) : null)
}

function mineCard(u, d) {
  const here = d.site === u.site, won = u.status === 'clear'
  const info = won ? h('small', { class: 'warn' }, t('ui_clear_left', time(u.left))) : u.late ? h('small', { class: 'warn' }, t('ui_late', money(u.rent), time(u.left)))
    : h('small', {}, t('ui_next', money(u.rent), time(u.left)))
  return h('div', { class: won || u.late ? 'card late' : 'card' }, heading(u.id, [place(u), size(u)], h('span', { class: won ? 'chip good' : 'chip' }, t(won ? 'ui_won' : 'ui_rented'))), info,
    h('div', { class: 'acts' },
      u.late ? button('go', t('ui_pay', money(u.rent)), 'pay' + u.id, () => act('pay', { id: u.id })) : null,
      here && !u.late ? button('go', t('ui_open'), 'open' + u.id, () => act('open', { id: u.id })) : null,
      here && !u.late ? sure('leave' + u.id, '', t(won ? 'ui_hand_in' : 'ui_leave'), t('ui_leave_sure'), () => act('leave', { id: u.id })) : null,
      here ? null : route(u)))
}

function auctionCard(u, d) {
  const amount = Math.floor(Number(S.bids[u.id] ?? u.min)), good = Number.isFinite(amount) && amount >= u.min
  const label = t('ui_your_bid') + ' ' + u.id
  const state = u.top ? h('span', { class: 'chip good' }, t('ui_highest')) : null
  return h('div', { class: 'card' }, heading(u.id, [place(u), size(u), t('ui_ends', time(u.left))], state, h('div', { class: 'price' }, u.bid ? money(u.bid) : '–', h('small', {}, t(u.bid ? 'ui_bid_now' : 'ui_no_bid')))),
    u.lost ? h('small', {}, t('err_tenant')) : h('div', { class: 'acts' },
      u.top ? null : [h('input', { class: 'field', type: 'text', inputMode: 'numeric', maxLength: 9, value: S.bids[u.id] ?? String(u.min), 'aria-label': label, 'data-key': 'in' + u.id, disabled: !d.canBid,
        onfocus: () => post('typing', { on: true }), onblur: () => post('typing', { on: false }),
        oninput: (e) => { S.bids[u.id] = e.target.value; S.confirm = null } }),
      S.confirm === 'bid' + u.id && good ? button('stop', t('ui_bid_sure', money(amount)), 'bid' + u.id, () => act('bid', { id: u.id, amount }))
        : button('go', t('ui_bid'), 'bid' + u.id, () => { // read when it is pressed: the box may have changed since the page was drawn
          const n = Math.floor(Number(S.bids[u.id] ?? u.min))
          if (!(n >= u.min)) return toast(t('err_low', u.min), false)
          S.confirm = 'bid' + u.id
          draw()
        }, !d.canBid)],
      route(u), u.top ? null : h('small', {}, t(d.canBid ? 'ui_least' : 'ui_bid_site', money(u.min)))))
}

const TABS = {
  here: (d) => [help(t('ui_here_help', d.days)), d.count >= d.max ? h('p', { class: 'help warn' }, t('err_limit', d.max)) : null, list(d.units).map((u) => hereCard(u, d))],
  mine: (d) => list(d.mine).length ? list(d.mine).map((u) => mineCard(u, d)) : help(t('ui_none')),
  auctions: (d) => [help(t('ui_auction_help', d.clearDays)), list(d.auctions).length ? list(d.auctions).map((u) => auctionCard(u, d)) : help(t('ui_no_auctions'))],
}

function draw() {
  const d = S.data
  if (!d) return
  if (S.tab === 'here' && !d.site) S.tab = 'mine'
  const close = t('ui_close'), scroll = app.querySelector('.view')?.scrollTop || 0
  const was = document.activeElement, key = was?.dataset?.key, at = was?.selectionStart, end = was?.selectionEnd
  const old = app.querySelector('.toast')
  const count = { mine: list(d.mine).length, auctions: list(d.auctions).length }
  app.setAttribute('aria-label', t('company'))
  app.replaceChildren(
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon('store')), h('h1', {}, d.site ? S.sites[d.site].name : t('company'), h('small', {}, t('ui_bank', money(d.bank)))),
      h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
    h('div', { class: 'tabs', role: 'tablist' }, Object.keys(TABS).filter((k) => k !== 'here' || d.site).map((k) => h('button', { class: 'btn', role: 'tab', 'data-key': 'tab' + k, 'aria-selected': String(S.tab === k),
      onclick: () => { S.tab = k; S.confirm = null; draw(); app.querySelector('.view').scrollTop = 0 } }, t('tab_' + k) + (count[k] ? ` (${count[k]})` : '')))),
    h('div', { class: 'view' }, TABS[S.tab](d)))
  if (old) app.append(old)
  app.querySelector('.view').scrollTop = scroll
  if (key) {
    const el = app.querySelector(`[data-key="${key}"]`)
    el?.focus()
    if (el?.tagName === 'INPUT') el.setSelectionRange(at, end)
  }
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'close') { app.hidden = true; app.replaceChildren(); S.data = null; clearInterval(timer) }
  if (data.action === 'open') {
    Object.assign(S, { labels: data.labels, sites: data.sites, data: data.data, tab: data.tab, confirm: null, busy: false, bids: {} })
    app.hidden = false
    draw()
    clearInterval(timer)
    timer = setInterval(refresh, 10000)
  }
})
window.addEventListener('mousedown', () => { pressed = true })
window.addEventListener('mouseup', () => { setTimeout(() => { pressed = false }, 50) })
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
