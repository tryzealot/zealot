// Dependency-free unit checks for Stimulus controllers. Run with `pnpm test`.
// A minimal scope/element stub replaces the DOM so these tests need no jsdom
// and work with just the already-installed @hotwired/stimulus package.
import test from 'node:test'
import assert from 'node:assert/strict'
import ModalController from '../../app/frontend/javascript/controllers/modal_controller.js'

function buildController() {
  const state = { shown: 0, removed: 0 }
  const element = {
    showModal() { state.shown += 1 },
    remove() { state.removed += 1 }
  }
  const controller = new ModalController({ scope: { element } })
  return { controller, element, state }
}

test('connect opens the dialog', () => {
  const { controller, state } = buildController()
  controller.connect()
  assert.equal(state.shown, 1)
})

test('click closes the dialog', () => {
  const { controller, state } = buildController()
  controller.close({ type: 'click' })
  assert.equal(state.removed, 1)
})

test('successful turbo:submit-end closes the dialog', () => {
  const { controller, state } = buildController()
  controller.close({ type: 'turbo:submit-end', detail: { success: true } })
  assert.equal(state.removed, 1)
})

test('failed turbo:submit-end keeps the dialog open so validation errors stay visible', () => {
  const { controller, state } = buildController()
  controller.close({ type: 'turbo:submit-end', detail: { success: false } })
  assert.equal(state.removed, 0)
})

test('close without an event clears the dialog', () => {
  const { controller, state } = buildController()
  controller.close()
  assert.equal(state.removed, 1)
})

test('disconnect clears the dialog', () => {
  const { controller, state } = buildController()
  controller.disconnect()
  assert.equal(state.removed, 1)
})
