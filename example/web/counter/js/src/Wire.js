import { WireJS } from 'WireJS'
import WireData from 'WireData'

export default class Wire {
	constructor(scope, signal, listener, replies = 0) {
		this._ = new WireJS(scope, signal, listener, replies)
		this._.wrapper = this
	}

	get signal() { return this._._signal; }
	get id() { return this._._id; }
	get listener() { return this._._listener; }
	get scope() { return this._._scope; }
	get replies() { return this._.replies; }

	transfer(data) { return this._.transfer(data) }
	clear() { this._.clear() }

	static get(signal, scope, listener, wireId) {
		return WireJS.get(signal, scope, listener, wireId).map(wjs => wjs.wrapper)
	}

	static getByWireId(wireId) {
		const wire = WireJS.getByWireId(wireId)
		return wire == null ? null : wire.wrapper
	}

	static add(scope, signal, listener, replies = 0) {
		let originalWire = new Wire(scope, signal, listener, replies)
		WireJS.attach(originalWire._)
		return originalWire
	}

	static send(signal, data = null, scope = null) {
		return WireJS.send(signal, data, scope)
	}

	static remove(signal, scope = null, listener = null) {
		return WireJS.remove(signal, scope, listener)
	}

	static data(key, value = null, getter = null) {
		let originalWireData = WireJS.data(key, value, getter)
		if (originalWireData.wrapper == null)
			return new WireData(originalWireData)
		return originalWireData.wrapper
	}
}
