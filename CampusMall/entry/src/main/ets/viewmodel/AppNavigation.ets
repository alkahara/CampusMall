import { Address } from '../model/Address';

export class PageState {
  refresh?: () => void;
  scopes: string[] = [];
  versions: number[] = [];
}
export interface PageRouteParams { page: PageState; }
export interface AddressRouteParams extends PageRouteParams {
  pickMode: boolean;
  address?: Address;
  defaultForNew?: boolean;
}
interface RouteIdentity extends PageRouteParams { orderId?: string; }

export class ClickGate {
  private last: Record<string, number> = {};
  allow(key: string, now: number = Date.now()): boolean {
    const previous = this.last[key];
    if (previous !== undefined && now >= previous && now - previous < 350) { return false; }
    this.last[key] = now; return true;
  }
}

export class AppNavigation {
  private paths: NavPathStack;
  private versions: Record<string, number> = {};
  private clicks: ClickGate = new ClickGate();
  constructor(paths: NavPathStack) { this.paths = paths; }
  private scopes(name: string): string[] {
    if (name === 'favorites') { return ['favorites']; }
    if (name === 'history') { return ['history']; }
    if (name === 'addresses' || name === 'address-editor') { return ['addresses']; }
    if (name === 'checkout') { return ['addresses', 'orders']; }
    if (name === 'budget') { return ['budget', 'orders']; }
    if (name === 'think-later') { return ['think-later', 'budget', 'orders']; }
    return [];
  }
  page(name: string): PageState {
    const page = new PageState(); page.scopes = this.scopes(name);
    page.versions = page.scopes.map((scope: string) => this.versions[scope] || 0);
    return page;
  }
  changed(scope: string): void { this.versions[scope] = (this.versions[scope] || 0) + 1; }
  acknowledgeCurrent(scope: string): void {
    const index = this.paths.size() - 1;
    if (index < 0) { return; }
    const page = (this.paths.getParamByIndex(index) as PageRouteParams).page;
    const position = page.scopes.indexOf(scope);
    if (position >= 0) { page.versions[position] = this.versions[scope] || 0; }
  }
  shown(param: PageRouteParams): void {
    const page = param.page;
    const versions = page.scopes.map((scope: string) => this.versions[scope] || 0);
    if (!versions.some((version: number, index: number) => version !== page.versions[index])) { return; }
    page.versions = versions; page.refresh?.();
  }
  refreshCurrent(): void {
    const index = this.paths.size() - 1;
    if (index >= 0) { this.shown(this.paths.getParamByIndex(index) as PageRouteParams); }
  }
  pushPath(info: NavPathInfo, animated: boolean = true): boolean {
    const param = info.param as RouteIdentity | undefined;
    const index = this.paths.size() - 1;
    if (index >= 0 && this.paths.getAllPathName()[index] === info.name) {
      const current = this.paths.getParamByIndex(index) as RouteIdentity;
      if ((current?.orderId || '') === (param?.orderId || '')) { return false; }
    }
    if (!param) { info.param = { page: this.page(info.name) } as PageRouteParams; }
    this.paths.pushPath(info, animated); return true;
  }
  replacePath(info: NavPathInfo): void { this.paths.replacePath(info); }
  pop(expectedName?: string): NavPathInfo | undefined {
    const size = this.paths.size();
    if (size === 0) { return undefined; }
    if (expectedName) {
      if (this.paths.getAllPathName()[size - 1] !== expectedName) { return undefined; }
    } else if (!this.clicks.allow('back')) { return undefined; }
    return this.paths.pop();
  }
  clear(): void { this.paths.clear(); }
}
